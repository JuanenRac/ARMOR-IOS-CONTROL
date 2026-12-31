// ARMOR-IOS-CONTROL - the actions of a notice: "Confirm" for a notice that knows its alarm (it acknowledges the alarm with the session the phone keeps, without opening the app) and "Open camera" for a
// notice about a camera (the app opens on that camera), as the Android app does.
// The notices are posted by the app itself from the news it read, so the actions travel in the notice: a category with the actions, and the ids in its user info.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>. GPL-3.0-or-later.
import Foundation

public enum NoticeActions {
    public static let categoryId = "armor.alarm.ack"
    public static let openCameraCategoryId = "armor.camera.open"
    public static let ackAndOpenCategoryId = "armor.alarm.ack.camera.open"
    public static let acknowledgeActionId = "armor.ack"
    public static let openCameraActionId = "armor.open_camera"
    public static let alarmKey = "alarm_id"
    public static let cameraKey = "camera_id"

    /// An id the server gave: letters, digits and dashes, short. Anything else is not acted on.
    public static func validAlarmId(_ id: String) -> Bool {
        !id.isEmpty && id.count <= 64 && id.unicodeScalars.allSatisfy { ($0 >= "A" && $0 <= "Z") || ($0 >= "a" && $0 <= "z") || ($0 >= "0" && $0 <= "9") || $0 == "-" || $0 == "_" }
    }

    private static func usable(alarm: String?) -> String? {
        guard let alarm, validAlarmId(alarm) else { return nil }
        return alarm
    }

    private static func usable(camera: String?) -> String? {
        guard let camera, OpenCamera.valid(camera) else { return nil }
        return camera
    }

    /// The user info of a notice: the ids the app may act on; nothing otherwise.
    public static func userInfo(alarmId: String?, cameraId: String? = nil) -> [String: String] {
        var info: [String: String] = [:]
        if let alarm = usable(alarm: alarmId) { info[alarmKey] = alarm }
        if let camera = usable(camera: cameraId) { info[cameraKey] = camera }
        return info
    }

    /// The category a notice carries: the one with the actions its facts allow, none when it allows none.
    public static func category(alarmId: String?, cameraId: String? = nil) -> String? {
        switch (usable(alarm: alarmId) != nil, usable(camera: cameraId) != nil) {
        case (true, true): return ackAndOpenCategoryId
        case (true, false): return categoryId
        case (false, true): return openCameraCategoryId
        case (false, false): return nil
        }
    }

    /// The alarm id read back from the user info of a notice that was answered; nil when it is not one the app may act on.
    public static func alarmId(from userInfo: [AnyHashable: Any]) -> String? {
        guard let id = userInfo[alarmKey] as? String, validAlarmId(id) else { return nil }
        return id
    }

    /// The camera id read back from the user info of a notice that was answered; nil when it is not one the app may act on.
    public static func cameraId(from userInfo: [AnyHashable: Any]) -> String? {
        guard let id = userInfo[cameraKey] as? String, OpenCamera.valid(id) else { return nil }
        return id
    }
}

extension NoticeActions {
    /// What the data of a push of the server says about the notice the system is going to show: the ids for its buttons, the category and whether it is urgent. Nil for a push that is not an event.
    public static func push(_ data: [AnyHashable: Any]) -> (info: [String: String], category: String?, critical: Bool, severity: String, kind: String)? {
        guard let type = data["type"] as? String, ["alarm", "alert", "node", "camera", "device"].contains(type) else { return nil }
        let alarm = type == "alarm" ? data["alarm_id"] as? String : nil
        let camera: String? = type == "camera" ? data["camera_id"] as? String : (type == "alarm" && data["source_type"] as? String == "camera" ? data["source"] as? String : nil)
        let severity = data["severity"] as? String ?? (type == "alert" ? "high" : "warning")
        let kind = type == "alarm" ? NoticeKinds.ofAlarm(data["source_type"] as? String) : type
        return (userInfo(alarmId: alarm, cameraId: camera), category(alarmId: alarm, cameraId: camera), severity == "critical", severity, kind)
    }
}

/// Whether the "Confirm" action of an alarm notice asks for the phone to be unlocked first. On by default (as in the Android app); the person can turn it off.
/// What a notice says on a locked phone. By default the whole text (and the picture, if asked for); the person can keep them out, and the notice then only says that something arrived.
public enum NoticePrivacy {
    /// The app group the app and its notification service extension share.
    public static let appGroup = "group.es.electrohobby3d.armor"
    private static let key = "notice_hide_text"
    public static func hidden(_ store: KeyValueStore) -> Bool { store.get(key) == "1" }
    public static func setHidden(_ store: KeyValueStore, _ on: Bool) { if on { store.put(key, "1") } else { store.remove(key) } }

    /// The title and the text a notice carries: those of the alarm, or the generic ones when the person keeps them hidden.
    public static func shown(title: String, text: String, hidden: Bool, generic: (title: String, text: String)) -> (title: String, text: String) {
        hidden ? generic : (title, text)
    }

    /// What a push shows once the notification service extension has seen it: its own words, or only the generic ones (no subtitle, no picture) while the person keeps the text hidden.
    public struct PushFace: Equatable {
        public let title: String
        public let subtitle: String
        public let body: String
        public let keepsAttachments: Bool
    }

    public static func pushFace(title: String, subtitle: String, body: String, hidden: Bool, generic: (title: String, text: String)) -> PushFace {
        hidden
            ? PushFace(title: generic.title, subtitle: "", body: generic.text, keepsAttachments: false)
            : PushFace(title: title, subtitle: subtitle, body: body, keepsAttachments: true)
    }

    /// What the voice says of a notice: the title and the text, or only the generic words while they are kept hidden.
    public static func spoken(title: String, text: String, hidden: Bool, generic: String) -> String {
        hidden ? generic : "\(title). \(text)"
    }
}

public enum AlarmConfirmLock {
    private static let key = "alarm_confirm_needs_unlock"
    public static func required(_ store: KeyValueStore) -> Bool { store.get(key) != "0" }
    public static func setRequired(_ store: KeyValueStore, _ on: Bool) { store.put(key, on ? "1" : "0") }

    /// A confirmation that comes from the Apple Watch is refused while the phone is locked and the person asked for the unlock; the watch may ask again once the phone is open.
    public static func watchRefused(required: Bool, phoneLocked: Bool) -> Bool { required && phoneLocked }
}
