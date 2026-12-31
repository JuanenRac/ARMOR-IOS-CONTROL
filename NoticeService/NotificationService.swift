// ARMOR-IOS-CONTROL - the notification service extension: the system hands it each push of the server that allows a change ("mutable-content") before showing it. It gives the notice its
// buttons, its sound and its urgency (as the person chose), and, when the person turned it on, replaces the words and the picture by neutral words. It opens no network connection and keeps nothing.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>. GPL-3.0-or-later.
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
        guard let content = request.content.mutableCopy() as? UNMutableNotificationContent else {
            contentHandler(request.content)
            return
        }
        if let push = NoticeActions.push(content.userInfo) {
            var info = content.userInfo
            for (key, value) in push.info { info[key] = value }
            content.userInfo = info
            if let category = push.category { content.categoryIdentifier = category }
            if NoticePreferences.load(store).decide(AlarmNotice(id: 0, title: "", text: "", severity: push.severity, kind: push.kind)) == .show {
                if content.sound == nil { content.sound = .default }
                content.interruptionLevel = push.critical ? .timeSensitive : .active
            } else {
                content.sound = nil
                content.interruptionLevel = .passive
            }
        }
        guard NoticePrivacy.hidden(store) else { contentHandler(content); return }
        let phone = String((Locale.preferredLanguages.first ?? "en").prefix(2))
        let translator = Translator(language: Translator.pick(saved: store.get("language"), phone: phone))
        let face = NoticePrivacy.pushFace(title: content.title, subtitle: content.subtitle, body: content.body, hidden: true, generic: (title: "A.R.M.O.R.", text: translator.tr("Hay un aviso nuevo")))
        content.title = face.title
        content.subtitle = face.subtitle
        content.body = face.body
        if !face.keepsAttachments { content.attachments = [] }
        contentHandler(content)
    }
}
