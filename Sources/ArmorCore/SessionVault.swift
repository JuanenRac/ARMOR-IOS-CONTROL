// ARMOR-IOS-CONTROL - keeps the session of the server between launches, so the app opens already signed in, and, only if the person ticks "remember me", the user name.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>. GPL-3.0-or-later.
//
// What is kept is the session cookie the server handed out. The password is typed once and never kept. Everything secret lives in the Keychain of the phone,
// which cannot be taken out of it. By default it is readable after the first unlocking of the phone since it started (so that the app can work after a restart); with the optional switch (off by
// default, with a visible warning) it is readable only while the phone is unlocked.
import Foundation

public enum SecretRead: Equatable, Sendable {
    case value(String)
    case absent
    /// There is something, but the phone is locked and cannot give it now: it is left alone, not taken for lost.
    case locked
}

/// Where the secrets are kept (the Keychain in the app, a dictionary in a test).
public protocol SecretStore: AnyObject {
    func read(_ key: String) -> SecretRead
    /// `tiedToUnlock` chooses the accessibility class of the item: only while the phone is unlocked, or after the first unlocking.
    /// False when the secret could not be kept; what was there before is then still there.
    @discardableResult
    func write(_ key: String, _ value: String, tiedToUnlock: Bool) -> Bool
    func remove(_ key: String)
}

public final class MemorySecrets: SecretStore {
    public var items: [String: (value: String, tied: Bool)] = [:]
    public var phoneLocked = false
    /// A test can make every write fail, as a full or locked Keychain would.
    public var failsToWrite = false
    public init() {}
    public func read(_ key: String) -> SecretRead {
        guard let item = items[key] else { return .absent }
        return item.tied && phoneLocked ? .locked : .value(item.value)
    }
    public func write(_ key: String, _ value: String, tiedToUnlock: Bool) -> Bool {
        if failsToWrite { return false }
        items[key] = (value, tiedToUnlock)
        return true
    }
    public func remove(_ key: String) { items[key] = nil }
}

/// What "remember me" keeps: the user name, never the password.
public struct RememberedLogin: Equatable, Sendable {
    public let username: String
}

public final class SessionVault {
    private let secrets: SecretStore
    private let prefs: KeyValueStore
    public init(secrets: SecretStore, prefs: KeyValueStore) {
        self.secrets = secrets; self.prefs = prefs
        dropKeptPassword()
    }

    /// Option of the person, off by default: the secrets are readable only while the phone is unlocked.
    public var tiedToUnlock: Bool { prefs.get("vault_tied") == "1" }

    /// Turns the option on or off and moves what is kept to the other accessibility class. Returns false when something could not be moved because the phone is locked.
    @discardableResult
    public func setTiedToUnlock(_ on: Bool) -> Bool {
        var moved = true
        for key in keptKeys() {
            switch secrets.read(key) {
            case .value(let text): if !secrets.write(key, text, tiedToUnlock: on) { moved = false }
            case .locked: moved = false
            case .absent: break
            }
        }
        if moved { prefs.put("vault_tied", on ? "1" : "0") }
        return moved
    }

    /// False while the secrets cannot be read for a reason that will pass (tied to the unlocking, and the phone is locked).
    public func readable() -> Bool {
        for key in keptKeys() { if secrets.read(key) == .locked { return false } }
        return true
    }

    static let cookieKey = "session_cookie"
    static let loginKey = "remembered_login"
    static let listKey = "session_origins"
    private static func keyOf(_ origin: String) -> String { cookieKey + "|" + origin }

    /// Every place that holds a secret: the session of the server in use, the remembered login, the list of servers and the session of each one.
    private func keptKeys() -> [String] {
        [Self.cookieKey, Self.loginKey, Self.listKey] + origins().map(Self.keyOf)
    }

    /// Remembers the session of `origin`. The session of the server in use stays where it always was, and each server also has a place of its own, so the sessions of several installations
    /// (the house, a workshop, a client) are kept at once and the phone can go back to one without typing the password again.
    public func saveSession(_ cookie: SessionCookie, origin: String) {
        let text = Self.join([origin, cookie.name, cookie.value])
        secrets.write(Self.cookieKey, text, tiedToUnlock: tiedToUnlock)
        secrets.write(Self.keyOf(origin), text, tiedToUnlock: tiedToUnlock)
        var known = origins()
        if !known.contains(origin) { known.append(origin); secrets.write(Self.listKey, Self.join(known), tiedToUnlock: tiedToUnlock) }
    }

    /// The servers that have a session kept here, in the order they were first saved (empty while the phone is locked and the list cannot be read).
    public func origins() -> [String] {
        guard case .value(let text) = secrets.read(Self.listKey) else { return [] }
        return Self.split(text).filter { !$0.isEmpty }
    }

    /// The kept session, for that origin only; nil when there is none, when it belongs to another server, or when the phone is locked (see `readable`).
    public func loadSession(origin: String) -> SessionCookie? {
        for key in [Self.keyOf(origin), Self.cookieKey] {
            guard case .value(let text) = secrets.read(key) else { continue }
            let parts = Self.split(text)
            if parts.count == 3, parts[0] == origin { return SessionCookie(name: parts[1], value: parts[2]) }
        }
        return nil
    }

    /// Forgets the session kept for one server (the others stay).
    public func forget(origin: String) {
        secrets.remove(Self.keyOf(origin))
        let left = origins().filter { $0 != origin }
        if left.isEmpty { secrets.remove(Self.listKey) } else { secrets.write(Self.listKey, Self.join(left), tiedToUnlock: tiedToUnlock) }
        if case .value(let text) = secrets.read(Self.cookieKey), Self.split(text).first == origin { secrets.remove(Self.cookieKey) }
    }

    /// Signing out: the session of the server in use is forgotten (the other servers keep theirs).
    public func dropSession() {
        if case .value(let text) = secrets.read(Self.cookieKey), let origin = Self.split(text).first { forget(origin: origin) }
        secrets.remove(Self.cookieKey)
    }

    /// Forgets every session kept, of every server.
    public func dropAllSessions() {
        for origin in origins() { secrets.remove(Self.keyOf(origin)) }
        secrets.remove(Self.listKey)
        secrets.remove(Self.cookieKey)
    }

    public func rememberLogin(origin: String, username: String) {
        secrets.write(Self.loginKey, Self.join([origin, username]), tiedToUnlock: tiedToUnlock)
    }

    public func rememberedLogin(origin: String) -> RememberedLogin? {
        dropKeptPassword()
        guard case .value(let text) = secrets.read(Self.loginKey) else { return nil }
        let parts = Self.split(text)
        guard parts.count == 2, parts[0] == origin else { return nil }
        return RememberedLogin(username: parts[1])
    }

    /// Earlier versions kept the password next to the user name. It is taken out of the Keychain and the name stays; a locked phone is tried again at the next reading. When the Keychain
    /// refuses the shorter value the whole entry is removed: forgetting the name is better than keeping the password.
    private func dropKeptPassword() {
        guard case .value(let text) = secrets.read(Self.loginKey) else { return }
        let parts = Self.split(text)
        guard parts.count > 2 else { return }
        if !secrets.write(Self.loginKey, Self.join(Array(parts.prefix(2))), tiedToUnlock: tiedToUnlock) { secrets.remove(Self.loginKey) }
    }

    public func forgetLogin() { secrets.remove(Self.loginKey) }

    /// The Keychain survives an uninstall and the preferences do not, so a reinstalled app could find the sessions and the remembered login of the earlier one. The first time this runs a
    /// marker is kept in the preferences; when that happens on an app with no other saved setting (`hasOtherSettings` false: no server was ever saved) everything is forgotten. An app
    /// that is being updated has its settings and keeps what it kept. True when the Keychain was cleaned.
    @discardableResult
    public func forgetIfReinstalled(hasOtherSettings: Bool) -> Bool {
        if prefs.get("install_marker") == "1" { return false }
        prefs.put("install_marker", "1")
        if hasOtherSettings { return false }
        forgetAll()
        return true
    }

    /// The way out of a locked app: forgets the session and the remembered login. The server and its alarms are not touched.
    public func forgetAll() { dropAllSessions(); forgetLogin() }

    // the three pieces are kept as one text with a separator that cannot be in any of them (a unit separator)
    private static let separator = "\u{1F}"
    private static func join(_ parts: [String]) -> String { parts.map { $0.replacingOccurrences(of: separator, with: "") }.joined(separator: separator) }
    private static func split(_ text: String) -> [String] { text.components(separatedBy: separator) }
}
