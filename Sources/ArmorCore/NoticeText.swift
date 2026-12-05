// ARMOR-IOS-CONTROL - hiding what a notice says: with the switch on, a notice only tells that there is a new one; the text and the picture are seen on opening the app. Off by default.
// An iPhone app cannot know whether the phone is locked when a notice arrives, so the switch holds for every notice. The app applies it to the notices it posts, and the notification
// service extension (NoticeService) to those that arrive by push while the app is closed; both read the same two values from the app group.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import Foundation

public enum NoticeText {
    /// The app group the app and its notification service extension share.
    public static let appGroup = "group.es.electrohobby3d.armor"
    private static let key = "notice_hide_text"

    public struct Shown: Equatable {
        public let title: String
        public let body: String
        public init(title: String, body: String) { self.title = title; self.body = body }
    }

    public static func hidden(_ store: KeyValueStore) -> Bool { store.get(key) == "1" }
    public static func setHidden(_ store: KeyValueStore, _ on: Bool) { store.put(key, on ? "1" : "0") }

    /// What takes the place of the text of every notice while the switch is on.
    public static func replacement(_ translator: Translator) -> Shown { Shown(title: "A.R.M.O.R.", body: translator.tr("Nuevo aviso")) }

    /// The words a notice is shown with: its own, or the neutral ones.
    public static func shown(title: String, body: String, hidden: Bool, translator: Translator) -> Shown {
        hidden ? replacement(translator) : Shown(title: title, body: body)
    }

    /// What the voice says of a notice: the title and the text, or only the neutral words while the text is hidden.
    public static func spoken(title: String, body: String, hidden: Bool, translator: Translator) -> String {
        hidden ? replacement(translator).body : "\(title). \(body)"
    }
}
