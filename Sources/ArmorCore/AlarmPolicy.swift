// ARMOR-IOS-CONTROL - which events wake the operator, how they read, and the memory that keeps one event from being announced twice.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>. GPL-3.0-or-later.
import Foundation

/// `severity` is "critical", "high" or "warning". `kind` says what the notice is about (see `NoticeKinds`) so that the person can switch kinds off.
public struct AlarmNotice: Equatable, Sendable {
    public let id: Int
    public let title: String
    public let text: String
    public let severity: String
    public let kind: String
    /// The alarm the notice is about, when the server said which: the notice then carries the action "Confirm".
    public let alarmId: String?
    /// The camera the notice is about (a camera that stopped answering): the notice can carry its picture.
    public let cameraId: String?
    /// The code of the alarm the notice stands for, when it is one.
    public let code: String?

    public init(id: Int, title: String, text: String, severity: String, kind: String = NoticeKinds.system, alarmId: String? = nil, cameraId: String? = nil, code: String? = nil) {
        self.id = id; self.title = title; self.text = text; self.severity = severity; self.kind = kind; self.alarmId = alarmId; self.cameraId = cameraId; self.code = code
    }
}

public enum AlarmPolicy {
    /// Alarms a phone never announces, shows or counts (the server tells the people who must know in silence).
    public static func isSilent(_ code: String?) -> Bool { code == "duress_disarm" }

    /// A fault of the electronics (BMS) of a battery is never kept discreet: it counts in the banner and in the counter of alarms, whatever the server says about battery notices.
    public static func isElectronicsFault(_ code: String?) -> Bool { code == "solar_battery_fault" }

    /// The alarm is a discreet battery notice: the server keeps it to a mark, unless it is a fault of the electronics.
    public static func isDiscreet(quiet: String?, code: String?) -> Bool { quiet != nil && !isElectronicsFault(code) }

    /// Told whatever the minimum: a critical alarm and the panic button.
    private static func alwaysTold(_ event: ArmorEvent) -> Bool { event.severity == "critical" || event.code == "panic" }

    /// Whether the notice level leaves the event out. A summary replaces the alarms held to be told together, a silenced device raises no notice and an event under `minLevel`
    /// (the minimum of this person) is not told. An event the server held only for its own minimum is told when this person asked for a lower one.
    public static func leftOut(_ event: ArmorEvent, minLevel: Int?) -> Bool {
        if event.held == "muted" || event.held == "grouped" { return true }
        if let level = event.level, let minLevel, level < minLevel, !alwaysTold(event) { return true }
        if event.held == "level", minLevel != nil { return false }
        return isDiscreet(quiet: event.quiet, code: event.code)
    }

    /// What a summary of repeated alarms says: how many, from how many places and about what.
    private static func summary(_ event: ArmorEvent, _ t: Translator) -> String {
        t.trf("%s avisos de %s equipos: %s", event.count ?? 1, event.devices ?? 1, AlarmText.text(event.code ?? "", t))
    }

    /// Older than this an event is history and wakes nobody, unless it raised an alarm that is still waiting.
    public static let maxAge: TimeInterval = 15 * 60

    /// Whether the event is older than `maxAge`; a time that cannot be read is not late.
    public static func isLate(_ at: String, now: Date) -> Bool {
        guard let then = TimeText.date(at) else { return false }
        return now.timeIntervalSince(then) > maxAge
    }

    /// The events that are still news: the recent ones and, of the older ones, one for each raised alarm that nobody has confirmed and that goes on. `active` nil means the alarms could not be
    /// read: the old raised alarms are then told rather than lost.
    public static func stillNews(_ events: [ArmorEvent], active: [Alarm]?, now: Date) -> [ArmorEvent] {
        var told = Set<String>()
        var kept = Set<Int>()
        for event in events.sorted(by: { $0.id > $1.id }) {
            if !isLate(event.at, now: now) { kept.insert(event.id); continue }
            guard event.type == "alarm", event.to == "raised" else { continue }
            guard let active else { kept.insert(event.id); continue }
            let found = active.first { alarm in
                !alarm.acknowledged && !alarm.cleared && (event.alarmId.map { $0 == alarm.id } ?? (alarm.code == event.code && alarm.sourceId == event.subject))
            }
            if let found, told.insert(found.id).inserted { kept.insert(event.id) }
        }
        return events.filter { kept.contains($0.id) }
    }

    /// A notice that arrives late says when it happened.
    public static func withTimes(_ notices: [AlarmNotice], of events: [ArmorEvent], now: Date, timeZone: TimeZone = .current) -> [AlarmNotice] {
        notices.map { notice in
            guard let event = events.first(where: { $0.id == notice.id }), isLate(event.at, now: now), let time = TimeText.short(event.at, now: now, timeZone: timeZone) else { return notice }
            return AlarmNotice(id: notice.id, title: notice.title, text: notice.text + " · " + time, severity: notice.severity, kind: notice.kind, alarmId: notice.alarmId, cameraId: notice.cameraId, code: notice.code)
        }
    }

    /// The events worth a notification, oldest first: a node reaching HIGH, a camera that stops answering, and (only while armed) a node that goes offline or silent.
    /// An alarm raised by a device, by solar or electrical equipment, by an alarm panel or by a network node always wakes the operator.
    public static func notices(_ events: [ArmorEvent], armed: Bool, _ t: Translator, minLevel: Int? = nil) -> [AlarmNotice] {
        let sources: Set<String> = ["device", "solar", "electrical", "network", "alarm"]
        return events.sorted { $0.id < $1.id }.compactMap { event in
            if isSilent(event.code) { return nil }
            if leftOut(event, minLevel: minLevel) { return nil }   // told before, silenced or under the minimum: in the history and on the screens, not announced
            switch true {
            case event.type == "alert" && event.to == "high":
                return AlarmNotice(id: event.id, title: t.tr("ALERTA ALTA"), text: t.trf("%s: %s objetivos", event.subject, event.targets ?? 0), severity: "high", kind: "alert")
            case event.type == "camera" && event.to == "offline":
                return AlarmNotice(id: event.id, title: t.tr("Cámara sin respuesta"), text: event.subject, severity: "high", kind: "camera", cameraId: NoticePhoto.validCameraId(event.subject) ? event.subject : nil)
            case event.type == "node" && armed && event.to == "offline":
                return AlarmNotice(id: event.id, title: t.tr("Nodo fuera de línea"), text: event.subject, severity: "high", kind: "node")
            case event.type == "node" && armed && event.to == "stale":
                return AlarmNotice(id: event.id, title: t.tr("Nodo en silencio"), text: event.subject, severity: "high", kind: "node")
            case event.type == "alarm" && event.to == "raised" && sources.contains(event.sourceType ?? ""):
                let severity = event.severity ?? "warning"
                return AlarmNotice(id: event.id, title: t.trf("ALARMA %s", AlarmText.severityLabel(severity, t)),
                                   text: (event.count ?? 1) > 1 ? summary(event, t) : "\(AlarmText.text(event.code ?? "", t)) · \(event.subject)", severity: severity, kind: NoticeKinds.ofAlarm(event.sourceType), alarmId: event.alarmId, code: event.code)
            default: return nil
            }
        }
    }

    private static func level(_ value: String?, _ t: Translator) -> String {
        switch value {
        case "normal": return "normal"
        case "review": return t.tr("revisar")
        case "high": return t.tr("ALTA")
        default: return value ?? ""
        }
    }
    private static func status(_ value: String?, _ t: Translator) -> String {
        switch value {
        case "online": return t.tr("en línea")
        case "offline": return t.tr("fuera de línea")
        case "stale": return t.tr("en silencio")
        case "unknown": return t.tr("desconocido")
        default: return value ?? ""
        }
    }
    private static func alarmState(_ value: String?, _ t: Translator) -> String {
        switch value {
        case "raised": return t.tr("generada")
        case "acknowledged": return t.tr("confirmada")
        case "cleared": return t.tr("cerrada")
        default: return value ?? ""
        }
    }
    private static func fieldLabel(_ field: String?, _ t: Translator) -> String {
        switch field {
        case "triggered": return t.tr("activado")
        case "open": return t.tr("abierto")
        case "on": return t.tr("encendido")
        case "locked": return t.tr("cerrada")
        case "tamper": return t.tr("manipulación")
        case "online": return t.tr("conexión")
        default: return field ?? ""
        }
    }
    private static func value(_ value: String?, _ t: Translator) -> String {
        switch value {
        case "true": return t.tr("sí")
        case "false": return t.tr("no")
        default: return value ?? ""
        }
    }

    /// One line for the history list.
    public static func describe(_ event: ArmorEvent, _ t: Translator) -> String {
        switch event.type {
        case "mode": return event.mode == "armed" ? t.tr("Sistema ARMADO") : t.tr("Sistema DESARMADO")
        case "alert": return t.trf("%s: %s → %s (%s objetivos)", event.subject, level(event.from, t), level(event.to, t), event.targets ?? 0)
        case "camera": return "\(event.subject): \(status(event.from, t)) → \(status(event.to, t))"
        case "alarm": return (event.count ?? 1) > 1 ? summary(event, t) : "\(AlarmText.text(event.code ?? "", t)) · \(event.subject) · \(alarmState(event.to, t))"
        case "device":
            let before = event.from.map { value($0, t) + " → " } ?? ""
            return "\(event.subject): \(fieldLabel(event.field, t)) \(before)\(value(event.to, t))"
        default:
            let before = event.from.map { status($0, t) + " → " } ?? ""
            return "\(event.subject): \(before)\(status(event.to, t))"
        }
    }
}

/// Remembers the newest event already handled so that neither the open app nor a refresh announces the same event twice. The first call only records a baseline: opening the app for the
/// first time must not replay the whole history as alarms. The key is the event id the server gives, which is also what a push carries, so a push and a poll never announce one event twice.
public final class SeenEvents: @unchecked Sendable {
    private let lock = NSLock()
    private var newest: Int?
    /// When the newest announced event happened: the numbers alone do not say which server they are of.
    private var newestAt: String?
    public init(newest: Int? = nil) { self.newest = newest }

    public var last: Int? { lock.lock(); defer { lock.unlock() }; return newest }

    /// Forgets the history that was followed (signing out): the next reading only records where the new one stands.
    public func reset() { lock.lock(); newest = nil; newestAt = nil; lock.unlock() }

    /// The events not seen before, oldest first.
    public func fresh(_ events: [ArmorEvent]) -> [ArmorEvent] {
        lock.lock(); defer { lock.unlock() }
        let last = events.max { $0.id < $1.id }
        // another server numbers from 1 on its own: its history ends before the number kept, or has another event under that number
        if let baseline = newest, let top = last?.id, top < baseline || events.contains(where: { $0.id == baseline && newestAt != nil && $0.at != newestAt }) {
            newest = nil
        }
        guard let baseline = newest else {
            newest = last?.id ?? 0
            newestAt = last?.at
            return []
        }
        // an event of an earlier day than the newest announced one is history, not news
        let day = newestAt.map { String($0.prefix(10)) }
        let unseen = events.filter { $0.id > baseline && (day == nil || String($0.at.prefix(10)) >= day!) }.sorted { $0.id < $1.id }
        if let last, last.id > baseline { newest = last.id; newestAt = last.at }
        return unseen
    }
}
