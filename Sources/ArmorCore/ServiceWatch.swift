// ARMOR-IOS-CONTROL - what the watch is told about the battery service mode. The watch only warns (it never gives an order): the phone follows the sessions of the server and, for every event of the
// mode, writes a short alert in the language of the person and hands it to the watch with the same messages as any other alert (needsAck is always false). The id of such an alert starts with "svc-",
// which is how the watch knows it is an event of the mode and raises a notification with a soft vibration; the questions that wait for an answer and a cut in the chain are stronger.
// The same rules as the Android app. Written without a Mac: not built or run yet.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>. GPL-3.0-or-later.
import Foundation

/// One event of the mode, as an alert for the watch. `clears` are the alerts of the same session that are over now (a question that was answered, the end of the session).
public struct ServiceWatchEvent: Equatable, Sendable {
    public let kind: String, alertId: String, title: String, text: String, severity: String
    public let ttlSeconds: Int
    public let clears: [String]
}

public enum ServiceWatch {
    public static let idPrefix = "svc-"
    public static let questionTtlSeconds = 600
    public static let otherTtlSeconds = 120

    /// The ids of the alerts of one session: one slot for the question that waits (a new question takes the place of the old one), and one per kind of event that is told once.
    public static func questionId(_ sessionId: String) -> String { "\(idPrefix)q-\(sessionId)" }
    public static func openedId(_ sessionId: String) -> String { "\(idPrefix)open-\(sessionId)" }
    public static func endedId(_ sessionId: String) -> String { "\(idPrefix)end-\(sessionId)" }
    public static func dataId(_ sessionId: String) -> String { "\(idPrefix)data-\(sessionId)" }
    public static func moveId(_ sessionId: String) -> String { "\(idPrefix)move-\(sessionId)" }
    public static func errorId(_ orderId: String) -> String {
        let kept = orderId.unicodeScalars.filter { ($0.value >= 48 && $0.value <= 57) || ($0.value >= 65 && $0.value <= 90) || ($0.value >= 97 && $0.value <= 122) || $0 == "_" || $0 == "-" }
        var tail = ""
        tail.unicodeScalars.append(contentsOf: kept.prefix(40))
        return idPrefix + "err-" + tail
    }
    public static func chainCutId(_ noticeId: Int) -> String { "\(idPrefix)cut-n\(max(noticeId, 0))" }

    public static func isServiceAlert(_ alertId: String) -> Bool { alertId.hasPrefix(idPrefix) }

    /// A cut in the chain of a battery group is an event of the mode too, and the strongest one.
    public static let chainCutSeverity = "critical"

    /// The make of a battery as it is read to the person: its id ("turbo-energy") with each word in capitals ("Turbo Energy"); nil when it is not known.
    public static func brandName(_ id: String?) -> String? {
        let words = (id ?? "").split(whereSeparator: { $0 == "-" || $0 == "_" || $0.isWhitespace }).map(String.init)
        if words.isEmpty || (words.count == 1 && words[0].lowercased() == "unknown") { return nil }
        return words.map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
    }

    /// The group, with the make of the battery of the session when the server says it ("solar-1/battery-1 (Pylontech)"): the wrist shows whose battery the warning is about.
    private static func place(_ s: ServiceSession) -> String { "\(s.node)/\(s.device)" + (brandName(s.batteryBrand).map { " (\($0))" } ?? "") }
    private static func cut(_ text: String, _ max: Int) -> String { String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(max)) }

    private static func event(_ kind: String, _ id: String, _ title: String, _ text: String, _ severity: String, _ ttl: Int, clears: [String] = []) -> ServiceWatchEvent {
        ServiceWatchEvent(kind: kind, alertId: id, title: cut(title, WatchRelay.titleMax), text: cut(text, WatchRelay.textMax), severity: severity, ttlSeconds: ttl, clears: clears)
    }

    public static func opened(_ s: ServiceSession, _ t: Translator) -> ServiceWatchEvent {
        event("opened", openedId(s.sessionId), t.tr("Mantenimiento abierto"), t.trf("Grupo %s: %s", place(s), BatteryServiceText.caseName(s.caseName, t)), "info", otherTtlSeconds)
    }

    public static func closed(_ s: ServiceSession, _ t: Translator) -> ServiceWatchEvent {
        event("closed", endedId(s.sessionId), t.tr("Mantenimiento cerrado"), t.trf("Grupo %s: %s", place(s), BatteryServiceText.outcomeName(s.outcome, t)), "info", otherTtlSeconds, clears: [questionId(s.sessionId), dataId(s.sessionId)])
    }

    public static func cancelled(_ s: ServiceSession, _ t: Translator) -> ServiceWatchEvent {
        event("cancelled", endedId(s.sessionId), t.tr("Mantenimiento cancelado"), t.trf("Grupo %s: %s", place(s), BatteryServiceText.phaseName("cancelled", t)), "info", otherTtlSeconds, clears: [questionId(s.sessionId), dataId(s.sessionId)])
    }

    /// A question of the node waits for the person: the time is over, a new serial to register, or something that does not match. Stronger than the rest.
    public static func question(_ s: ServiceSession, _ t: Translator) -> ServiceWatchEvent {
        switch s.question {
        case "overdue": return event("overdue", questionId(s.sessionId), t.tr("Tiempo superado"), t.trf("Grupo %s: se pasó el tiempo previsto. Hay que decidir.", place(s)), "warning", questionTtlSeconds)
        case "serial_new": return event("new_battery", questionId(s.sessionId), t.tr("Batería nueva por registrar"), t.trf("Grupo %s: hay una serie nueva. Léela con el QR para darla de alta.", place(s)), "warning", questionTtlSeconds)
        default: return event("discrepancy", questionId(s.sessionId), t.tr("Discrepancia en el grupo"), t.trf("Grupo %s: %s", place(s), BatteryServiceText.question(s.question, t)), "warning", questionTtlSeconds)
        }
    }

    /// The time of a session went over without the node having asked yet.
    public static func overdue(_ s: ServiceSession, _ t: Translator) -> ServiceWatchEvent {
        event("overdue", questionId(s.sessionId), t.tr("Tiempo superado"), t.trf("Grupo %s: se pasó el tiempo previsto.", place(s)), "warning", questionTtlSeconds)
    }

    /// The difference of voltage between the module and the group is over the limit.
    public static func voltage(_ s: ServiceSession, _ t: Translator) -> ServiceWatchEvent {
        event("discrepancy", questionId(s.sessionId), t.tr("Discrepancia en el grupo"), t.trf("Grupo %s: diferencia de tensión de %s mV.", place(s), s.voltageDeltaMv ?? 0), "warning", questionTtlSeconds)
    }

    /// The group stopped reading (or is read only up to a battery) because of the maintenance: told softly, it is not a fault.
    public static func groupData(_ s: ServiceSession, _ t: Translator) -> ServiceWatchEvent {
        if s.groupData == "partial" {
            return event("group_cut", dataId(s.sessionId), t.tr("Grupo cortado"), t.trf("Grupo %s: cadena cortada a partir de la batería %s (mantenimiento).", place(s), s.blindFrom ?? 1), "info", otherTtlSeconds)
        }
        return event("group_cut", dataId(s.sessionId), t.tr("Grupo cortado"), t.trf("Grupo %s: sin datos por mantenimiento, no es una avería.", place(s)), "info", otherTtlSeconds)
    }

    /// A battery that left a group in a move and is in transit: nobody took it in yet, or the second half was cancelled.
    public static func inTransit(_ s: ServiceSession, _ t: Translator) -> ServiceWatchEvent {
        event("in_transit", moveId(s.sessionId), t.tr("Batería en tránsito"), t.trf("Grupo %s: la batería salió y ninguna sesión la ha recibido todavía.", place(s)), "info", otherTtlSeconds)
    }

    /// An order that the node refused or did not answer.
    public static func error(orderId: String, node: String, device: String, refusal: String?, _ t: Translator) -> ServiceWatchEvent {
        event("error", errorId(orderId), t.tr("Error en el mantenimiento"), t.trf("Grupo %s/%s: %s", node, device, BatteryServiceText.refusal(refusal ?? "", t)), "info", otherTtlSeconds)
    }

    /// An event with no text of its own: it only takes an alert off the watch (its title and text are never sent).
    static func clearOf(_ alertId: String) -> ServiceWatchEvent {
        ServiceWatchEvent(kind: "clear", alertId: alertId, title: "", text: "", severity: "info", ttlSeconds: otherTtlSeconds, clears: [alertId])
    }
}

/// Follows the sessions of the server from one reading to the next and says what is new. The first reading only learns what is already there (nothing is announced for a session that was open
/// before), and what a reading brings twice is told once.
public final class ServiceWatchTracker: @unchecked Sendable {
    private let lock = NSLock()
    private var seen: [String: ServiceSession]?
    private var seenOrders = Set<String>()

    public init() {}

    /// Forgets everything: the next reading is the first one (the option of the watch was switched).
    public func reset() { lock.lock(); defer { lock.unlock() }; seen = nil; seenOrders.removeAll() }

    public func update(_ board: ServiceBoard, _ t: Translator) -> [ServiceWatchEvent] {
        lock.lock(); defer { lock.unlock() }
        let before = seen
        var now: [String: ServiceSession] = [:]
        for s in board.sessions { now[s.sessionId] = s }
        seen = now
        let orders = board.orders.filter { $0.state == "refused" || $0.state == "no_answer" }
        guard let before else { for o in orders { seenOrders.insert(o.id) }; return [] }
        var out: [ServiceWatchEvent] = []
        for s in board.sessions {
            let prev = before[s.sessionId]
            let stranded = s.linkWarning == "no_partner" || s.linkWarning == "partner_cancelled"
            if prev == nil {
                if s.isOpen { out.append(ServiceWatch.opened(s, t)) } else { continue }
            } else if let prev, prev.isOpen && !s.isOpen {
                out.append(s.phase == "closed" ? ServiceWatch.closed(s, t) : ServiceWatch.cancelled(s, t))
                if stranded { out.append(ServiceWatch.inTransit(s, t)) }
                continue
            }
            if let prev, !prev.isOpen, !s.isOpen, s.linkWarning != prev.linkWarning, stranded { out.append(ServiceWatch.inTransit(s, t)); continue }
            if !s.isOpen { continue }
            let was = prev?.question ?? "none"
            if s.question != "none" && s.question != was { out.append(ServiceWatch.question(s, t)) }
            else if s.question == "none" && was != "none" { out.append(ServiceWatch.clearOf(ServiceWatch.questionId(s.sessionId))) }
            if s.question == "none" && s.overdue && prev?.overdue != true { out.append(ServiceWatch.overdue(s, t)) }
            if s.question == "none" && s.voltageOver && prev?.voltageOver != true { out.append(ServiceWatch.voltage(s, t)) }
            if s.groupData != "reading" && s.groupData != prev?.groupData { out.append(ServiceWatch.groupData(s, t)) }
            else if s.groupData == "reading", let prev, prev.groupData != "reading" { out.append(ServiceWatch.clearOf(ServiceWatch.dataId(s.sessionId))) }
        }
        for o in orders where seenOrders.insert(o.id).inserted { out.append(ServiceWatch.error(orderId: o.id, node: o.node, device: o.device, refusal: o.refusal, t)) }
        return out
    }
}
