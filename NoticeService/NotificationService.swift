// ARMOR-IOS-CONTROL - the notification service extension: the system hands it each push of the server that allows a change ("mutable-content") before showing it. It only does one
// thing, and only when the person turned it on in the app: the words and the picture of the notice are replaced by neutral words. It opens no network connection and keeps nothing.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import Foundation
import UserNotifications
import ArmorCore

/// The values the app copies to the app group for this extension (the same names as in the preferences of the app).
private final class GroupStore: KeyValueStore {
    private let defaults = UserDefaults(suiteName: NoticePrivacy.appGroup)
    func get(_ key: String) -> String? { defaults?.string(forKey: "armor." + key) }
    func put(_ key: String, _ value: String) { defaults?.set(value, forKey: "armor." + key) }
    func remove(_ key: String) { defaults?.removeObject(forKey: "armor." + key) }
}

final class NotificationService: UNNotificationServiceExtension {
    override func didReceive(_ request: UNNotificationRequest, withContentHandler contentHandler: @escaping (UNNotificationContent) -> Void) {
        let store = GroupStore()
        guard NoticePrivacy.hidden(store), let content = request.content.mutableCopy() as? UNMutableNotificationContent else {
            contentHandler(request.content)
            return
        }
        let phone = String((Locale.preferredLanguages.first ?? "en").prefix(2))
        let translator = Translator(language: Translator.pick(saved: store.get("language"), phone: phone))
        content.title = "A.R.M.O.R."
        content.subtitle = ""
        content.body = translator.tr("Hay un aviso nuevo")
        content.attachments = []
        contentHandler(content)
    }
}
