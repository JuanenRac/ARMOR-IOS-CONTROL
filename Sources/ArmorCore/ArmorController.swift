// ARMOR-IOS-CONTROL - the use cases of the app (sign in, refresh, arm, disarm, acknowledge, silence, ask the assistant) without any screen, so they are tested with a fake server.
// The screens only show `state` and call these methods.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>. GPL-3.0-or-later.
import Foundation

/// Why an order did not go out, apart from the server's own refusals (those are `ArmorApiError`).
public enum ControllerError: Error, Equatable, Sendable {
    /// The person did not pass the lock of the phone: nothing was done.
    case lockRefused
    /// The role of the signed-in user only lets it look.
    case readOnly
    /// The server does not allow this person this one action (it announced its capabilities and the action is not among them).
    case notAllowed
    /// Not signed in.
    case notSignedIn
    /// The proof of identity the server asked for was not given.
    case elevationDeclined
    /// What the person may do could not be read yet, so no order goes out.
    case factsUnknown
}

public struct ArmorState: Equatable, Sendable {
    public var origin: String?
    public var signedIn = false
    public var facts = SessionFacts()
    /// False until the server has said what this person may do (the question is asked again at each reading until it answers).
    public var factsKnown = false
    public var snapshot = ArmorSnapshot()
    /// When the state shown was read; nil while the server has not said whether the system is armed: it is then neither armed nor disarmed.
    public var statusAt: Date?
    /// When the alarms shown were read; nil while they have not been.
    public var alarmsAt: Date?
    public var statusKnown: Bool { statusAt != nil }
    public var alarmsKnown: Bool { alarmsAt != nil }
    public var active: [Alarm] = []
    public var recent: [Alarm] = []
    public var events: [ArmorEvent] = []
    public var panels: [AlarmPanelView] = []
    public var profiles: [ArmProfileView] = []
    /// The arming modes of the server; nil until it has answered (and kept as it was against an older server that never does).
    public var armingModes: ArmingModesView?
    public var commandsEnabled = false
    /// What the badge and the start screen count: the alarms that wait, without the discreet battery notices.
    public var unseenAlarms: Int { AlarmBannerPolicy.waiting(active).count }
    /// Every alarm nobody has confirmed, discreet ones included: what "confirm all" confirms.
    public var unconfirmedAlarms: Int { active.filter { !$0.acknowledged }.count }
    public var lastRefreshFailed = false
    public init() {}
}

/// Asks the person to prove who they are again (the server asks it for critical actions from outside the house); nil when they decline.
public typealias ElevationAsker = @Sendable () async -> (password: String, code: String)?

public final class ArmorController: @unchecked Sendable {
    public let api: ArmorApi
    public let vault: SessionVault
    public let gate: LockGate
    public let lockSettings: LockSettings
    public let translator: Translator
    private let lock = NSLock()
    private var current = ArmorState()
    private let seen = SeenEvents()
    private let levelLock = NSLock()
    private var levels: (origin: String, asked: Date, effective: Int?)?
    private var panicSending = false
    // which session the readings belong to and in which order they started: an answer that arrives late must not put back an older state
    private var session = 0
    private var started = 0
    private var applied = 0
    /// Where the clock comes from (a test gives its own).
    public var now: @Sendable () -> Date = { Date() }
    /// Notices found by the reading that follows an order: they wait here for the next reading the app asks for.
    private var heldNotices: [AlarmNotice] = []
    /// The trusted phone of the app (nil in a test or a preview: then nothing is renewed). Set once, before the first sign-in.
    public var trusted: TrustedPhone?

    public init(api: ArmorApi, vault: SessionVault, gate: LockGate, lockSettings: LockSettings, translator: Translator) {
        self.api = api; self.vault = vault; self.gate = gate; self.lockSettings = lockSettings; self.translator = translator
    }

    public var state: ArmorState { lock.lock(); defer { lock.unlock() }; return current }
    private func update(_ change: (inout ArmorState) -> Void) { lock.lock(); change(&current); lock.unlock() }

    private func ticket() -> (session: Int, order: Int) { lock.lock(); defer { lock.unlock() }; started += 1; return (session, started) }
    private func sameSession(_ ticket: (session: Int, order: Int)) -> Bool { lock.lock(); defer { lock.unlock() }; return ticket.session == session }
    /// Applies a reading only when it belongs to the session in use and no newer one (or an order) came in between.
    private func apply(_ ticket: (session: Int, order: Int), _ change: (inout ArmorState) -> Void) {
        lock.lock(); defer { lock.unlock() }
        guard ticket.session == session, ticket.order > applied else { return }
        applied = ticket.order
        change(&current)
    }
    /// The readings already under way show what was there before this moment: they are dropped.
    private func dropEarlierReadings() { lock.lock(); applied = started; lock.unlock() }
    /// A new session (another server, another person, or none): nothing read before it is shown.
    private func newSession(_ state: ArmorState) { lock.lock(); session += 1; current = state; heldNotices = []; lock.unlock() }
    private func origin() throws -> String {
        guard let origin = state.origin, state.signedIn else { throw ControllerError.notSignedIn }
        return origin
    }

    // MARK: sign in

    /// The password goes to the server once. With `remember` the user and the password are kept in the Keychain; without it nothing of them is kept.
    public func signIn(origin: String, username: String, password: String, remember: Bool) async throws -> SignIn {
        let outcome = try await api.signIn(origin, username: username, password: password)
        if outcome == .done { try await opened(origin, username: username, password: remember ? password : nil) }
        else { var next = ArmorState(); next.origin = origin; newSession(next) }
        return outcome
    }

    /// The second step: the challenge of the first and the code of the app (or a recovery code).
    public func completeSignIn(origin: String, challenge: String, code: String, username: String, password: String?) async throws {
        try await api.completeSignIn(origin, challenge: challenge, code: code)
        try await opened(origin, username: username, password: password)
    }

    private func opened(_ origin: String, username: String, password: String?) async throws {
        if let password { vault.rememberLogin(origin: origin, username: username, password: password) } else { vault.forgetLogin() }
        if let cookie = api.sessionCookie(origin) { vault.saveSession(cookie, origin: origin) }
        var next = ArmorState()
        next.origin = origin; next.signedIn = true
        if let facts = try? await api.sessionFacts(origin) {
            lockSettings.server = ServerLock.parse(facts.deviceLock)   // a question that failed leaves what was last asked
            next.facts = facts; next.factsKnown = true
        }
        newSession(next)
    }

    /// Opens the app already signed in when the server still honours the kept session; false when the person must sign in (the kept session is dropped when the server refused it).
    public func restore(origin: String) async -> Bool {
        if let cookie = vault.loadSession(origin: origin) {
            api.restoreSessionCookie(origin, cookie)
        } else {
            // nothing kept: a trusted phone can still open the session by signing a challenge
            guard await trusted?.renew(origin) == true else { return false }
        }
        do {
            let facts = try await sessionFactsRenewing(origin)
            if facts.role.isEmpty { vault.forget(origin: origin); api.forgetSession(origin); return false }
            lockSettings.server = ServerLock.parse(facts.deviceLock)
            if let renewed = api.sessionCookie(origin) { vault.saveSession(renewed, origin: origin) }
            enter(origin, facts)
            return true
        } catch let error as ArmorApiError {
            if error.isUnauthorized { vault.forget(origin: origin); api.forgetSession(origin) }
            return false
        } catch { return false }
    }

    /// The session of `origin` is the one in use: what was read stays only when it is the same server with the session still open.
    private func enter(_ origin: String, _ facts: SessionFacts) {
        let before = state
        var next = before.origin == origin && before.signedIn ? before : ArmorState()
        next.origin = origin; next.signedIn = true; next.facts = facts; next.factsKnown = true
        if before.origin == origin && before.signedIn { update { $0 = next } } else { newSession(next) }
    }

    /// Goes to another address. With `sameServer` (the two addresses of one installation) what was read stays and, when nothing is kept for the new address, the session in use is taken there, only
    /// over https so that the certificate of the server is checked. False when no session could be opened there: the state is left as it was.
    public func move(to origin: String, sameServer: Bool, from other: String? = nil) async -> Bool {
        let before = state
        if before.origin == origin, before.signedIn { return true }
        if sameServer, let old = other ?? before.origin {
            let carried = origin.hasPrefix("https://") ? (api.sessionCookie(old) ?? vault.loadSession(origin: old)) : nil
            if let cookie = vault.loadSession(origin: origin) ?? carried {
                api.restoreSessionCookie(origin, cookie)
                if let facts = try? await api.sessionFacts(origin), !facts.role.isEmpty {
                    lockSettings.server = ServerLock.parse(facts.deviceLock)
                    vault.saveSession(api.sessionCookie(origin) ?? cookie, origin: origin)
                    if before.signedIn { update { $0.origin = origin; $0.facts = facts; $0.factsKnown = true } } else { enter(origin, facts) }
                    return true
                }
                api.forgetSession(origin)
            }
        }
        return await restore(origin: origin)
    }

    /// Leaves the server in use without closing its session: nothing of it is shown any more.
    public func leave() {
        newSession(ArmorState())
        seen.reset()
    }

    /// "I cannot unlock": every session kept on the phone is closed at its server when it can be asked, the trusted phone ends, and nothing is kept.
    public func abandonAll() async {
        for origin in vault.origins() {
            if let cookie = vault.loadSession(origin: origin) { api.restoreSessionCookie(origin, cookie) }
            await trusted?.end(origin)
            try? await api.closeSession(origin)
            api.forgetSession(origin)
        }
        trusted?.switchOff()
        vault.forgetAll()
        leave()
    }

    /// The facts of the session; when the server refuses the session and this phone is a trusted one, a new session is opened by signing a challenge and the question is asked once more.
    private func sessionFactsRenewing(_ origin: String) async throws -> SessionFacts {
        do { return try await api.sessionFacts(origin) } catch let error as ArmorApiError where error.isUnauthorized {
            guard await trusted?.renew(origin) == true else { throw error }
            return try await api.sessionFacts(origin)
        }
    }

    /// Registers this phone as a trusted one on the server in use, when the person asked for it and the server offers it (a server that wants a new proof of identity first is left for the switch to ask).
    /// With an `asker`, a server that wants a new proof of identity first is answered: the person is asked, the proof is given and the registration is tried once more.
    @discardableResult
    public func trustThisPhone(asker: ElevationAsker? = nil) async -> TrustResult {
        guard let phone = trusted, let origin = state.origin, state.signedIn else { return .unavailable }
        let result = await phone.register(origin, offered: state.facts.trustedDevices)
        guard result == .needsProof, let asker, let proof = await asker() else { return result }
        do { try await api.elevate(origin, password: proof.password, code: proof.code) } catch { return .failed }
        return await phone.register(origin, offered: state.facts.trustedDevices)
    }

    /// The person turned the switch off: the server forgets this phone and so does the app. False when the server did not: the phone is then still trusted there and it is kept to try again.
    @discardableResult
    public func untrustThisPhone(asker: ElevationAsker? = nil) async -> Bool {
        guard let phone = trusted, let origin = state.origin else { return true }
        do { try await phone.remove(origin); return true }
        catch let error as ArmorApiError where error.isElevationRequired {
            guard let asker, let proof = await asker() else { return false }
            do { try await api.elevate(origin, password: proof.password, code: proof.code); try await phone.remove(origin); return true } catch { return false }
        } catch { return false }
    }

    /// Ends the session at the server (whatever it says) and forgets it here.
    public func signOut(forgetLogin: Bool = true) async {
        if let origin = state.origin {
            await trusted?.end(origin)   // a signed-out phone is no longer trusted by the server (asked while the session still stands)
            try? await api.closeSession(origin)
            api.forgetSession(origin)
        }
        vault.dropSession()
        if forgetLogin { vault.forgetLogin() }
        leave()
    }

    // MARK: the notice level

    private func keptLevel(_ origin: String) -> (asked: Date, effective: Int?)? {
        levelLock.lock(); defer { levelLock.unlock() }
        guard let levels, levels.origin == origin else { return nil }
        return (levels.asked, levels.effective)
    }

    /// Remembers the minimum that applies to this person, as the server just said it.
    public func keepNoticeLevel(_ origin: String, _ effective: Int?) {
        levelLock.lock(); defer { levelLock.unlock() }
        levels = (origin, Date(), effective)
    }

    /// The minimum to apply now: what the server said less than five minutes ago, else it is asked again; a server that cannot be asked leaves what was known.
    private func minimumLevel(_ origin: String) async -> Int? {
        let kept = keptLevel(origin)
        if let kept, Date().timeIntervalSince(kept.asked) < 300 { return kept.effective }
        var effective = kept?.effective
        do { effective = try await api.noticeLevels(origin).effective }
        catch let error as ArmorApiError { if error.status == 404 { effective = nil } }
        catch {}
        keepNoticeLevel(origin, effective)
        return effective
    }

    // MARK: reading

    /// Reads the status, the alarms and the history; returns the notices of what is new since the last time (the first call only records where the history stands).
    @discardableResult
    public func refresh() async -> [AlarmNotice] {
        let fresh = await refresh(afterRenewal: false)
        return takeHeld() + fresh
    }

    private func hold(_ notices: [AlarmNotice]) { lock.lock(); heldNotices += notices; lock.unlock() }
    private func takeHeld() -> [AlarmNotice] { lock.lock(); defer { lock.unlock() }; let held = heldNotices; heldNotices = []; return held }

    private static func attempt<T>(_ call: () async throws -> T) async -> Result<T, Error> {
        do { return .success(try await call()) } catch { return .failure(error) }
    }

    /// Each answer is taken on its own: a list that fails does not throw away the state that did arrive.
    private func refresh(afterRenewal: Bool) async -> [AlarmNotice] {
        let origin: String
        guard let known = state.origin, state.signedIn else { return [] }
        origin = known
        let mine = ticket()
        async let asked = Self.attempt { [api] in try await api.status(origin) }
        async let listed = Self.attempt { [api] in try await api.alarms(origin) }
        async let told = Self.attempt { [api] in try await api.history(origin, limit: 50, before: nil, after: nil) }
        let (status, list, history) = await (asked, listed, told)
        let errors = [status.error, list.error, history.error].compactMap { $0 }
        if errors.contains(where: { ($0 as? ArmorApiError)?.isUnauthorized == true }) {
            guard sameSession(mine) else { return [] }
            if !afterRenewal, await trusted?.renew(origin) == true {
                if let renewed = api.sessionCookie(origin) { vault.saveSession(renewed, origin: origin) }
                return await refresh(afterRenewal: true)
            }
            var next = ArmorState()
            next.origin = origin; next.lastRefreshFailed = true
            newSession(next)
            return []
        }
        var facts: SessionFacts?
        if !state.factsKnown { facts = try? await api.sessionFacts(origin) }
        let panels = try? await api.alarmPanels(origin)
        let modes = try? await api.armingModes(origin)
        let events = try? history.get()
        var news: [ArmorEvent] = []
        var minLevel: Int?
        if let events {
            news = await withGap(origin, events)
            minLevel = await minimumLevel(origin)
        }
        guard sameSession(mine) else { return [] }
        let snapshot = try? status.get()
        let alarms = try? list.get()
        let time = now()
        let fresh = AlarmPolicy.stillNews(seen.fresh(news), active: alarms?.active, now: time)
        let armed = snapshot?.armed ?? state.snapshot.armed
        let notices = AlarmPolicy.withTimes(AlarmPolicy.notices(fresh, armed: armed, translator, minLevel: minLevel), of: fresh, now: time)
        keepRenewedSession(origin)
        if let facts, !facts.role.isEmpty { lockSettings.server = ServerLock.parse(facts.deviceLock) }
        apply(mine) { state in
            if let snapshot, snapshot.hasMode { state.snapshot = snapshot; state.statusAt = time }
            if let alarms { state.active = alarms.active; state.recent = alarms.recent; state.alarmsAt = time }
            if let events { state.events = events }
            if let panels { state.panels = panels }
            if let modes { state.armingModes = modes }
            if let facts, !facts.role.isEmpty { state.facts = facts; state.factsKnown = true }
            state.lastRefreshFailed = !errors.isEmpty
        }
        return notices
    }

    /// The newest events with no gap: when more than a window of them came between two readings, the ones in between are asked for, page by page.
    private func withGap(_ origin: String, _ newest: [ArmorEvent]) async -> [ArmorEvent] {
        guard let last = seen.last, let top = newest.map(\.id).max(), let bottom = newest.map(\.id).min(), top >= last, bottom > last + 1 else { return newest }
        var gap: [ArmorEvent] = []
        var cursor = last
        for _ in 0..<5 {
            guard let page = try? await api.history(origin, limit: 200, before: nil, after: cursor), let reached = page.map(\.id).max() else { break }
            gap += page
            cursor = reached
            if cursor >= bottom - 1 { break }
        }
        var ids = Set<Int>()
        return (gap + newest).filter { ids.insert($0.id).inserted }
    }

    /// The server may change the cookie on any request (session rotation): the one it handed out last is the one to keep.
    private func keepRenewedSession(_ origin: String) {
        guard let cookie = api.sessionCookie(origin), cookie != vault.loadSession(origin: origin) else { return }
        vault.saveSession(cookie, origin: origin)
    }

    /// What would leave the perimeter blind or noisy, asked before arming.
    public func preflight() async throws -> Preflight { try await api.preflight(try origin()) }

    // MARK: orders

    /// Runs an order behind the lock of the phone, and, if the server asks for a new proof of identity, asks the person and tries again once.
    public func guarded(reason: String, needs: String = CapabilityAction.operate, asker: ElevationAsker? = nil, _ action: @escaping @Sendable (String) async throws -> Void) async throws {
        let origin = try origin()
        if !state.factsKnown, let facts = try? await api.sessionFacts(origin), !facts.role.isEmpty { update { $0.facts = facts; $0.factsKnown = true } }
        guard state.factsKnown else { throw ControllerError.factsUnknown }
        guard state.facts.canChange else { throw ControllerError.readOnly }
        guard state.facts.can(needs) else { throw ControllerError.notAllowed }
        guard await gate.allow(reason: reason) else { throw ControllerError.lockRefused }
        do { try await action(origin) }
        catch let error as ArmorApiError where error.isElevationRequired {
            guard let asker, let proof = await asker() else { throw ControllerError.elevationDeclined }
            try await api.elevate(origin, password: proof.password, code: proof.code)
            try await action(origin)
        }
        dropEarlierReadings()
        hold(await refresh(afterRenewal: false))
    }

    /// Where to open the panel of a node through the server: with a ticket on the origin of its own when the server asks for that, under the API otherwise. From outside the house the server may
    /// ask for the proof of identity first. It only opens a page, so it does not ask for the lock of the phone, as opening it never did.
    public func nodePanel(_ nodeId: String, asker: ElevationAsker? = nil) async throws -> PanelAddress? {
        let origin = try origin()
        guard let under = NodeServerPanel.address(origin: origin, nodeId: nodeId) else { return nil }
        do {
            return try await api.nodePanelTicket(origin, nodeId: nodeId) ?? PanelAddress(first: under, address: under)
        } catch let error as ArmorApiError where error.isElevationRequired {
            guard let asker, let proof = await asker() else { throw ControllerError.elevationDeclined }
            try await api.elevate(origin, password: proof.password, code: proof.code)
            return try await api.nodePanelTicket(origin, nodeId: nodeId) ?? PanelAddress(first: under, address: under)
        }
    }

    public func arm(asker: ElevationAsker? = nil) async throws {
        try await guarded(reason: translator.tr("Armar el sistema"), needs: CapabilityAction.arm, asker: asker) { [api] origin in try await api.setMode(origin, mode: "armed", pin: nil) }
    }

    public func disarm(pin: String?, asker: ElevationAsker? = nil) async throws {
        try await guarded(reason: translator.tr("Desarmar el sistema"), needs: CapabilityAction.disarm, asker: asker) { [api] origin in try await api.setMode(origin, mode: "disarmed", pin: pin) }
    }

    /// Arms the system in a mode of the server (Away, Home or Night). Behind the lock of the phone like arming; a refusal that the picker answers (the confirmation of a mode with nothing assigned, a
    /// PIN) comes as an `ArmorApiError` whose `code` says which.
    public func armInMode(_ mode: String, pin: String?, confirmUnassigned: Bool, asker: ElevationAsker? = nil) async throws {
        try await guarded(reason: translator.tr("Armar el sistema"), needs: CapabilityAction.arm, asker: asker) { [api] origin in
            try await api.setArmingMode(origin, mode: mode, pin: pin, confirmUnassigned: confirmUnassigned)
        }
    }

    public func armPanel(_ node: String, mode: String, force: Bool, profile: String?, asker: ElevationAsker? = nil) async throws {
        try await guarded(reason: translator.trf("Armar %s", node), needs: CapabilityAction.arm, asker: asker) { [api] origin in
            try await api.sendAlarmCommand(origin, node: node, mode: mode, force: force, pin: nil, profile: profile)
        }
    }

    public func disarmPanel(_ node: String, pin: String?, asker: ElevationAsker? = nil) async throws {
        try await guarded(reason: translator.trf("Desarmar %s", node), needs: CapabilityAction.disarm, asker: asker) { [api] origin in
            try await api.sendAlarmCommand(origin, node: node, mode: nil, force: false, pin: pin, profile: nil)
        }
    }

    public func silencePanel(_ node: String, pin: String?, asker: ElevationAsker? = nil) async throws {
        try await guarded(reason: translator.tr("Silenciar la alarma"), asker: asker) { [api] origin in try await api.silenceAlarmSiren(origin, node: node, pin: pin) }
    }

    /// The hidden panic gesture was made: asks the server for the silent duress alarm. Nothing shows, whatever happens (no message, no sound): the person may be watched, so it also goes without the lock of
    /// the phone. Only while the server offers it and the person may operate; a 404 means the option was turned off since the session began, so the app stops listening; a lost connection is tried once more
    /// after two seconds.
    private func beginPanic() -> Bool { lock.lock(); defer { lock.unlock() }; if panicSending { return false }; panicSending = true; return true }
    private func endPanic() { lock.lock(); panicSending = false; lock.unlock() }

    public func panicGesture() async {
        let now = state
        guard let origin = now.origin, now.signedIn, now.facts.panicGesture, now.facts.canChange else { return }
        guard beginPanic() else { return }
        defer { endPanic() }
        var tries = 0
        while true {
            do { try await api.panicGesture(origin); return }
            catch let error as ArmorApiError {
                if error.status == 404 { update { $0.facts.panicGesture = false }; return }
                tries += 1
                if error.status != nil || tries >= PanicGesture.tries { return }
                try? await Task.sleep(nanoseconds: PanicGesture.retryMs * 1_000_000)
            } catch { return }
        }
    }

    public func acknowledge(_ id: String) async throws { try await guarded(reason: translator.tr("Confirmar"), needs: CapabilityAction.acknowledge, asker: nil) { [api] origin in try await api.acknowledgeAlarm(origin, id: id) } }
    public func acknowledgeAll() async throws { try await guarded(reason: translator.tr("Confirmar todas"), needs: CapabilityAction.acknowledge, asker: nil) { [api] origin in try await api.acknowledgeAllAlarms(origin) } }

    public func markFalseAlarm(_ id: String, value: Bool?) async throws { try await guarded(reason: translator.tr("Marcar como falsa alarma"), needs: CapabilityAction.operate, asker: nil) { [api] origin in try await api.markFalseAlarm(origin, id: id, value: value) } }

    public func command(device: SiteDevice, command: String, confirmed: Bool, asker: ElevationAsker? = nil) async throws {
        try await guarded(reason: translator.tr("Dispositivos"), asker: asker) { [api] origin in try await api.commandDevice(origin, id: device.id, command: command, confirm: confirmed) }
    }

    // MARK: assistant

    /// One written command to the assistant. Arming and disarming need a second turn with the token of the first answer; that second turn is the person's confirmation and goes behind the lock.
    public func ask(_ text: String, confirmation: String?) async throws -> VoiceReply {
        let origin = try origin()
        if confirmation != nil, !(await gate.allow(reason: translator.tr("Confirmar"))) { throw ControllerError.lockRefused }
        return try await api.voiceCommand(origin, text: text, language: translator.language, confirmation: confirmation)
    }
}

extension Result {
    var error: Failure? { if case .failure(let error) = self { return error }; return nil }
}
