// ARMOR-IOS-CONTROL - the alarms on an Apple Watch: what the phone says to the watch of ARMOR-WATCH and what it does with the confirmation that comes back. Off by default.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>. GPL-3.0-or-later.
//
// The contract is the one of ARMOR-WATCH (docs/watch_alert_contract.json): four messages (the switch of the relay, an alert, the clear of an alert and the confirmation), a version, limits of size
// and an alert that lives at most ten minutes. It is the same as ARMOR-ANDROID-CONTROL sends to a Wear OS watch; only the carrier differs (WatchConnectivity here). The phone sends only the title and the
// text of a notice the person would see and only while the person turned the option on. The confirmation from the watch is a request, not an order: the phone acts only on an alert it sent a moment
// ago, once, and acknowledges it with its own session.
import Foundation

/// Whatever carries a message to the watch: WatchConnectivity on a phone, a list in a test.
public protocol WatchTransport: AnyObject {
    func send(path: String, payload: String)
}

/// The messages that could not reach the watch yet: each waits only as long as the alert lives, and never more than `capacity` of them.
public final class WatchOutbox: @unchecked Sendable {
    public static let capacity = 32
    private let now: () -> Int64
    private let lock = NSLock()
    private var waiting: [(payload: String, expiresAt: Int64)] = []

    public init(now: @escaping () -> Int64 = { Int64(Date().timeIntervalSince1970) }) { self.now = now }

    /// Keeps a message; only alerts and their clears wait (the rest says what is true when it is sent and is made again).
    public func keep(_ payload: String) {
        guard let data = payload.data(using: .utf8), let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any], let type = object["type"] as? String, type == "alert" || type == "alert_clear" else { return }
        let ttl = object["ttlSeconds"] as? Int ?? WatchRelay.criticalTtlSeconds
        lock.lock(); defer { lock.unlock() }
        waiting.append((payload, now() + Int64(ttl)))
        while waiting.count > Self.capacity { waiting.removeFirst() }
    }

    /// Takes everything still alive, oldest first.
    public func drain() -> [String] {
        lock.lock(); defer { lock.unlock() }
        let time = now()
        let alive = waiting.filter { $0.expiresAt > time }.map(\.payload)
        waiting = []
        return alive
    }
}

/// The alerts the phone sent and that the watch may confirm: alert id to the alarm it stands for, for a while, and never more than `capacity`.
public final class SentAlerts {
    public static let capacity = 32

    private struct Entry { let alertId: String; let alarmId: String; let expiresAt: Int64 }

    private let now: () -> Int64
    private let lock = NSLock()
    private var entries: [Entry] = []   // oldest first

    public init(now: @escaping () -> Int64) { self.now = now }

    public func remember(alertId: String, alarmId: String, ttlSeconds: Int) {
        lock.lock(); defer { lock.unlock() }
        entries.removeAll { $0.alertId == alertId }
        entries.append(Entry(alertId: alertId, alarmId: alarmId, expiresAt: now() + Int64(ttlSeconds)))
        while entries.count > Self.capacity { entries.removeFirst() }
    }

    /// The alerts of these alarms, taken out: what the watch must stop showing.
    public func closed(_ alarmIds: Set<String>) -> [String] {
        lock.lock(); defer { lock.unlock() }
        let gone = entries.filter { alarmIds.contains($0.alarmId) }.map(\.alertId)
        entries.removeAll { alarmIds.contains($0.alarmId) }
        return gone
    }

    public var isEmpty: Bool { lock.lock(); defer { lock.unlock() }; return entries.isEmpty }

    /// The alarm of `alertId` when the phone sent it and it has not expired; one confirmation only (the entry is used up).
    public func take(_ alertId: String) -> String? {
        lock.lock(); defer { lock.unlock() }
        guard let index = entries.firstIndex(where: { $0.alertId == alertId }) else { return nil }
        let entry = entries.remove(at: index)
        return entry.expiresAt > now() ? entry.alarmId : nil
    }
}

public enum WatchRelay {
    public static let protocolVersion = 1
    public static let pathToWatch = "/armor/alert"
    public static let pathToPhone = "/armor/alert/ack"
    public static let titleMax = 60
    public static let textMax = 160
    public static let criticalTtlSeconds = 600
    public static let otherTtlSeconds = 120

    private static let idMax = 64
    /// Marks the phrases of this file for the translation tables.
    private static func tr(_ es: String) -> String { es }
    private static let enabledKey = "watch_relay"

    /// The alerts that can still be confirmed from the watch.
    public static let sent = SentAlerts { Int64(Date().timeIntervalSince1970) }

    public static func enabled(_ store: KeyValueStore) -> Bool { store.get(enabledKey) == "true" }
    public static func setEnabled(_ store: KeyValueStore, _ on: Bool) { store.put(enabledKey, String(on)) }

    public static func severity(of severity: String) -> String {
        switch severity {
        case "critical": return "critical"
        case "high": return "warning"
        default: return "info"
        }
    }

    private static func ttl(of notice: AlarmNotice) -> Int { notice.severity == "critical" ? criticalTtlSeconds : otherTtlSeconds }

    public static func validId(_ id: String) -> Bool {
        !id.isEmpty && id.utf16.count <= idMax && id.unicodeScalars.allSatisfy { ($0.value >= 48 && $0.value <= 57) || ($0.value >= 65 && $0.value <= 90) || ($0.value >= 97 && $0.value <= 122) || $0 == "_" || $0 == "-" }
    }

    /// The id of the alert: the alarm the notice tells about, or a number of the notice.
    public static func alertId(of notice: AlarmNotice) -> String {
        if notice.code == "solar_chain_cut" { return ServiceWatch.chainCutId(notice.id) }   // an event of the battery service mode too, so the watch tells it apart
        if let alarm = notice.alarmId, validId(alarm) { return alarm }
        return "n\(max(notice.id, 0))"
    }

    private static func json(_ object: [String: Any]) -> String {
        let data = (try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])) ?? Data()
        return String(data: data, encoding: .utf8) ?? ""
    }

    public static func relayMessage(_ on: Bool) -> String { json(["type": "relay", "protocolVersion": protocolVersion, "enabled": on]) }

    public static func clearMessage(_ alertId: String) -> String { json(["type": "alert_clear", "protocolVersion": protocolVersion, "alertId": alertId]) }

    /// What became of a confirmation of the watch: true, the server took it; false, it was not carried out.
    public static func resultMessage(_ alertId: String, done: Bool) -> String { json(["type": "alert_result", "protocolVersion": protocolVersion, "alertId": alertId, "done": done]) }

    /// What the watch is told after a confirmation, in order: the outcome, and after a success that the alert is over.
    public static func answers(_ alertId: String, done: Bool) -> [String] { done ? [resultMessage(alertId, done: true), clearMessage(alertId)] : [resultMessage(alertId, done: false)] }

    /// The start of a text that fits in `max` UTF-16 units, the way the watch counts them (an emoji takes two or more), without cutting a character in half.
    static func clipped(_ text: String, _ max: Int) -> String {
        var out = ""
        var used = 0
        for character in text {
            used += character.utf16.count
            if used > max { break }
            out.append(character)
        }
        return out
    }

    /// What takes off the watch the alerts of the alarms that were confirmed (or closed) somewhere else.
    public static func followed(active: [Alarm], recent: [Alarm]) -> [String] {
        let done = Set((active.filter { $0.acknowledged } + recent).map(\.id))
        return sent.closed(done).map(clearMessage)
    }

    /// The alert message of a notice, or nil when it has nothing to say (the watch refuses an empty title or text).
    public static func alertMessage(_ notice: AlarmNotice) -> String? {
        let title = clipped(notice.title.trimmingCharacters(in: .whitespacesAndNewlines), titleMax)
        let text = clipped(notice.text.trimmingCharacters(in: .whitespacesAndNewlines), textMax)
        if title.isEmpty || text.isEmpty { return nil }
        // a cut in the chain of a battery group is an event of the battery service mode and the strongest one: the watch raises its notification with the strongest vibration and never offers to confirm it
        let cut = notice.code == "solar_chain_cut"
        let needsAck = !cut && (notice.alarmId.map(validId) ?? false)
        return json(["type": "alert", "protocolVersion": protocolVersion, "alertId": alertId(of: notice), "severity": cut ? ServiceWatch.chainCutSeverity : severity(of: notice.severity), "title": title, "text": text, "needsAck": needsAck, "ttlSeconds": cut ? criticalTtlSeconds : ttl(of: notice)])
    }

    /// What to send for a notice, in order: the relay switch (a watch that started again is off until the phone says otherwise) and the alert; empty when the option is off or the notice says nothing.
    /// The alert is remembered, when it can be confirmed.
    public static func messages(for notice: AlarmNotice, enabled: Bool) -> [String] {
        guard enabled, let alert = alertMessage(notice) else { return [] }
        if let alarm = notice.alarmId, validId(alarm), notice.code != "solar_chain_cut" { sent.remember(alertId: alertId(of: notice), alarmId: alarm, ttlSeconds: ttl(of: notice)) }
        return [relayMessage(true), alert]
    }

    /// The messages of one event of the battery service mode: what it takes off the watch first, then the alert itself (an event that only clears has no alert).
    public static func serviceMessages(_ event: ServiceWatchEvent) -> [String] {
        event.clears.map(clearMessage) + (event.kind == "clear" ? [] : [serviceAlertMessage(event)].compactMap { $0 })
    }

    /// The alert of an event of the mode: it never asks for a confirmation, the watch only warns. Nil when it has nothing to say.
    public static func serviceAlertMessage(_ event: ServiceWatchEvent) -> String? {
        if event.title.isEmpty || event.text.isEmpty || !validId(event.alertId) { return nil }
        return json(["type": "alert", "protocolVersion": protocolVersion, "alertId": event.alertId, "severity": event.severity, "title": event.title, "text": event.text, "needsAck": false, "ttlSeconds": event.ttlSeconds])
    }

    /// The very short solar view for the watch: where the house is fed from, the panels, the energy of the day and the battery of one inverter, or a line per inverter. Only what is being read now
    /// (no example, nothing old); nil when there is nothing to say. Display only. `translate` turns a Spanish phrase into the language of the person.
    public static func solarMessage(_ overview: SolarOverview, _ translate: (String) -> String) -> String? {
        let live = overview.devices.filter { $0.inverter != nil && !$0.stale && !$0.example }
        guard let first = live.first, let r = first.inverter else { return nil }
        var lines: [String]
        if live.count == 1 {
            lines = [translate(SolarSupply.phrase(SolarSupply.house(r, stale: false))), translate(tr("Total FV")) + " " + SolarText.watts(r.pvW)]
            if let today = r.energy?.pvTodayWh { lines.append(translate(tr("Energía solar de hoy")) + " " + String(format: "%.2f kWh", today / 1000)) }
            lines.append(translate(tr("Batería")) + " " + SolarText.percent(r.batteryPercent))
        } else {
            lines = live.compactMap { device in device.inverter.map { device.name + ": " + translate(SolarSupply.phrase(SolarSupply.house($0, stale: false))) + ", " + SolarText.watts($0.pvW) } }
        }
        return json(["type": "solar", "protocolVersion": protocolVersion, "title": String(translate(tr("La casa se alimenta de")).prefix(titleMax)),
                     "text": String(lines.joined(separator: "\n").prefix(textMax)), "ttlSeconds": criticalTtlSeconds])
    }

    /// The least time between two reads of the solar equipment made only for the watch: half of the life of the view.
    public static let solarEverySeconds: TimeInterval = TimeInterval(criticalTtlSeconds / 2)

    /// Whether the solar equipment should be read again for the watch at `now` (a monotonic time in seconds), `last` being the last read or send (nil: none yet).
    public static func solarDue(last: TimeInterval?, now: TimeInterval) -> Bool {
        guard let last else { return true }
        return now - last >= solarEverySeconds
    }

    /// The alert id of a confirmation from the watch, or nil when the text is not one (strict: the type, the version and nothing else that is not expected).
    private struct Ack: Decodable {
        let type: String
        let protocolVersion: Int
        let alertId: String
    }

    public static func parseAck(_ text: String) -> String? {
        guard text.utf16.count <= 512, let data = text.data(using: .utf8), let ack = try? JSONDecoder().decode(Ack.self, from: data),
              ack.type == "alert_ack", ack.protocolVersion == protocolVersion, validId(ack.alertId) else { return nil }
        return ack.alertId
    }

    /// What the phone does with a confirmation that came from the watch: the alert id and the alarm to acknowledge, once, or nil (not enabled, an alert the phone did not send, one that expired or one already used).
    public static func alarmToAcknowledge(enabled: Bool, text: String) -> (alertId: String, alarmId: String)? {
        guard enabled, let alertId = parseAck(text), let alarm = sent.take(alertId) else { return nil }
        return (alertId, alarm)
    }
}
