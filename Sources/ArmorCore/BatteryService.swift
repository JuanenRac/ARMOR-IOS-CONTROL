// ARMOR-IOS-CONTROL - the battery service mode as the phone needs it: the order of the phases (the table of the shared contract, the same one the node and the server follow), the two stickers
// (the one on a battery and the one on the slot of a group), what the person is told before a module is taken away, the questions of the node and what may answer them, the book of batteries by
// serial number and the move of a battery from a group to another as two linked sessions. Pure: tested on a computer. Nothing here talks to a battery. The same rules as the Android app.
// Written without a Mac: not built or run yet.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>. GPL-3.0-or-later.
import Foundation

public enum ServicePhases {
    public static let all = ["preparing", "group_off", "removed", "rewired", "group_on", "verifying", "awaiting_answer", "closed", "cancelled"]
    public static let final: Set<String> = ["closed", "cancelled"]
    /// The phases a step order moves an open session to (the others are reached by the node, by closing or by cancelling).
    public static let stepTargets = ["group_off", "removed", "rewired", "group_on", "verifying"]
    /// The cases a person opens for a module that stays in its group or is added; moving a battery between groups is the two linked cases `moveOut` and `moveIn`.
    public static let cases = ["short", "long", "swap", "add"]
    public static let moveOut = "move_out"
    public static let moveIn = "move_in"
    public static let allCases = cases + [moveOut, moveIn]

    /// The table of the shared contract (service_phases.json): which phase may follow which.
    public static let transitions: [String: [String]] = [
        "preparing": ["group_off", "cancelled"],
        "group_off": ["removed", "cancelled"],
        "removed": ["rewired", "group_on", "cancelled"],
        "rewired": ["removed", "group_on", "cancelled"],
        "group_on": ["verifying", "cancelled"],
        "verifying": ["closed", "awaiting_answer", "group_off", "cancelled"],
        "awaiting_answer": ["verifying", "closed", "group_off", "cancelled"],
        "closed": [],
        "cancelled": [],
    ]
    public static let casePath: [String: [String]] = [
        "short": ["preparing", "group_off", "removed", "group_on", "verifying", "closed"],
        "long": ["preparing", "group_off", "removed", "rewired", "group_on", "verifying", "closed"],
        "swap": ["preparing", "group_off", "removed", "group_on", "verifying", "awaiting_answer", "verifying", "closed"],
        "add": ["preparing", "group_off", "removed", "group_on", "verifying", "awaiting_answer", "verifying", "closed"],
        "move_out": ["preparing", "group_off", "removed", "rewired", "group_on", "verifying", "closed"],
        "move_in": ["preparing", "group_off", "removed", "group_on", "verifying", "closed"],
    ]
    public static let caseOutcomes: [String: [String]] = [
        "short": ["reinstated"], "long": ["retired"], "swap": ["replaced", "reinstated"], "add": ["added"], "move_out": ["moved_out", "reinstated"], "move_in": ["moved_in"],
    ]
    public static let questionAnswers: [String: [String]] = [
        "overdue": ["keep_waiting", "leave_retired"],
        "serial_new": ["new_battery", "missing_battery", "check_cable"],
        "serial_missing": ["missing_battery", "check_cable"],
        "count_mismatch": ["missing_battery", "check_cable"],
        "voltage_mismatch": ["accept_voltage", "check_cable"],
        "cable_check": ["check_cable", "missing_battery"],
        "serial_conflict": ["check_cable"],
    ]
    /// What the list says of the link of a move: the battery left and nobody took it in yet, the other half is still open, or the other half was cancelled and the battery is still in transit.
    public static let linkWarnings = ["no_partner", "partner_open", "partner_cancelled"]
    public static let maxExpectedMinutes = 43200

    public static func isOpen(_ phase: String) -> Bool { !final.contains(phase) }
    public static func nextSteps(_ phase: String) -> [String] { (transitions[phase] ?? []).filter { stepTargets.contains($0) } }
    public static func answersFor(_ question: String) -> [String] { questionAnswers[question] ?? [] }

    /// The step the case normally takes next; nil where the node moves by itself (verifying, awaiting an answer) or the session is over.
    public static func expectedStep(caseName: String, phase: String) -> String? {
        if !isOpen(phase) || phase == "awaiting_answer" { return nil }
        guard let path = casePath[caseName], let at = path.firstIndex(of: phase), at + 1 < path.count else { return nil }
        let next = path[at + 1]
        return stepTargets.contains(next) && (transitions[phase] ?? []).contains(next) ? next : nil
    }

    /// The phases of the path of a case, once each, in order.
    public static func pathOf(_ caseName: String) -> [String] {
        var seen = Set<String>()
        return (casePath[caseName] ?? []).filter { seen.insert($0).inserted }
    }

    /// The place of the phase in the path of its case, and how many phases the path has.
    public static func progress(caseName: String, phase: String) -> (index: Int, total: Int) {
        let path = pathOf(caseName)
        return (phase == "cancelled" ? 0 : max(0, path.firstIndex(of: phase) ?? 0), path.count)
    }
}

/// A sticker read with the camera.
public enum Scanned: Equatable, Sendable {
    case battery(brand: String, serial: String)
    case slot(node: String, device: String, position: Int)
    case other
}

/// The two stickers: ARMOR-BAT:<brand>:<serial> on a battery and ARMOR-SLOT:<node>:<group>:<position> on the slot of a group. The position is where the module sits on the chain (its bus address).
public enum ServiceCodes {
    public static let batteryPrefix = "ARMOR-BAT:"
    public static let slotPrefix = "ARMOR-SLOT:"
    private static let maxField = 64
    private static let hex = Array("0123456789ABCDEF")

    private static func plain(_ byte: UInt8) -> Bool { byte > 0x20 && byte < 0x7f && byte != 0x3a && byte != 0x25 }
    private static func matches(_ text: String, _ pattern: String) -> Bool { text.range(of: pattern, options: .regularExpression) != nil }

    private static func escape(_ field: String) -> String {
        var out = ""
        for byte in field.utf8 {
            if plain(byte) { out.append(Character(UnicodeScalar(byte))) } else { out.append("%"); out.append(hex[Int(byte >> 4)]); out.append(hex[Int(byte & 15)]) }
        }
        return out
    }

    private static func hexValue(_ scalar: Unicode.Scalar) -> UInt8? {
        switch scalar.value {
        case 48...57: return UInt8(scalar.value - 48)
        case 97...102: return UInt8(scalar.value - 97 + 10)
        case 65...70: return UInt8(scalar.value - 65 + 10)
        default: return nil
        }
    }

    private static func unescape(_ field: String) -> String? {
        if field.isEmpty { return nil }
        let scalars = Array(field.unicodeScalars)
        var bytes: [UInt8] = []
        var at = 0
        while at < scalars.count {
            let c = scalars[at]
            if c == "%" {
                guard at + 2 < scalars.count, let high = hexValue(scalars[at + 1]), let low = hexValue(scalars[at + 2]) else { return nil }
                bytes.append(high << 4 | low)
                at += 3
            } else if c.value < 0x80, plain(UInt8(c.value)) {
                bytes.append(UInt8(c.value))
                at += 1
            } else { return nil }
            if bytes.count > maxField { return nil }
        }
        return String(bytes: bytes, encoding: .utf8)
    }

    /// The brand as the server names it: lowercase letters and digits, any other run a single "-"; "unknown" when nothing is left.
    public static func brandId(_ maker: String?) -> String {
        let id = (maker ?? "").lowercased().replacingOccurrences(of: "[^a-z0-9]+", with: "-", options: .regularExpression).trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        return id.isEmpty ? "unknown" : id
    }

    public static func encodeBattery(brand: String, serial: String) -> String? {
        if brand.isEmpty || serial.isEmpty || brand.utf8.count > maxField || serial.utf8.count > maxField { return nil }
        return batteryPrefix + escape(brand) + ":" + escape(serial)
    }

    public static func decodeBattery(_ text: String?) -> Scanned? {
        guard let text, text.count > batteryPrefix.count, text.hasPrefix(batteryPrefix) else { return nil }
        let parts = String(text.dropFirst(batteryPrefix.count)).components(separatedBy: ":")
        guard parts.count == 2, let brand = unescape(parts[0]), let serial = unescape(parts[1]) else { return nil }
        return .battery(brand: brand, serial: serial)
    }

    public static func encodeSlot(node: String, device: String, position: Int) -> String? {
        if !matches(node, "^[a-z0-9_-]+$") || !matches(device, "^[a-z0-9_-]+$") || position < 1 || position > 16 { return nil }
        return "\(slotPrefix)\(node):\(device):\(position)"
    }

    /// The node, group and position of a slot sticker; nil for anything else (a leading zero, another case, a fourth colon, a position outside 1 to 16).
    public static func decodeSlot(_ text: String?) -> Scanned? {
        guard let text, text.hasPrefix(slotPrefix) else { return nil }
        let parts = String(text.dropFirst(slotPrefix.count)).components(separatedBy: ":")
        guard parts.count == 3, !parts[2].isEmpty, parts[2].count <= 3, matches(parts[2], "^[0-9]+$"), let position = Int(parts[2]) else { return nil }
        return encodeSlot(node: parts[0], device: parts[1], position: position) == text ? .slot(node: parts[0], device: parts[1], position: position) : nil
    }

    public static func classify(_ text: String?) -> Scanned { decodeBattery(text) ?? decodeSlot(text) ?? .other }
}

/// The modules a group reports, in the order of the chain: the group is a battery port of a node and each module has its address on the bus.
public struct ServiceModule: Equatable, Sendable {
    public let n: Int
    public let serial: String?
    public let voltageV: Double?
    public init(n: Int, serial: String?, voltageV: Double?) { self.n = n; self.serial = serial; self.voltageV = voltageV }
}

public struct ServiceGroup: Equatable, Sendable, Identifiable {
    public let node: String, device: String, name: String, brand: String
    public let modules: [ServiceModule]
    public let example: Bool
    public init(node: String, device: String, name: String, brand: String, modules: [ServiceModule], example: Bool) {
        self.node = node; self.device = device; self.name = name; self.brand = brand; self.modules = modules; self.example = example
    }
    public var key: String { node + "/" + device }
    public var id: String { key }
    public var master: Int? { modules.first?.n }
    public func moduleBySerial(_ serial: String) -> ServiceModule? { modules.first { $0.serial?.lowercased() == serial.lowercased() } }
}

public struct ChainEffect: Equatable, Sendable {
    public let warnings: [String]
    public let blindFrom: Int?, blindTo: Int?
    public let blindCount: Int
}

public struct NewBattery: Equatable, Sendable {
    public let ok: Bool
    public let serial: String?
    public let reason: String?
    public init(ok: Bool, serial: String? = nil, reason: String? = nil) { self.ok = ok; self.serial = serial; self.reason = reason }
}

public enum ServiceRules {
    /// The groups of batteries the nodes report, with their modules in the order of the chain.
    public static func groups(_ solar: SolarOverview?) -> [ServiceGroup] {
        (solar?.devices ?? []).compactMap { device -> ServiceGroup? in
            guard let reading = device.battery else { return nil }
            let modules = reading.stack.sorted { $0.number < $1.number }.map { ServiceModule(n: $0.number, serial: $0.serial.isEmpty ? nil : $0.serial, voltageV: $0.voltageV) }
            return ServiceGroup(node: device.nodeId, device: device.device, name: device.name.isEmpty ? device.device : device.name, brand: ServiceCodes.brandId(reading.manufacturer), modules: modules, example: device.example)
        }.sorted { $0.key < $1.key }
    }

    /// What taking the module at `position` away does to the group: always the current and the switching off and on; the master takes the whole group's communication with it; a module of the middle
    /// cuts the chain from it to the last one (and a bridge of the communication cable can close the gap); a module that goes back, or a new one, needs its voltage checked.
    public static func chainEffect(_ group: ServiceGroup, position: Int, caseName: String) -> ChainEffect {
        var warnings = ["current_flowing", "power_cycle_required"]
        let last = group.modules.last?.n ?? position
        let master = group.master == position
        let adding = caseName == "add" || caseName == ServicePhases.moveIn   // a module that comes in takes nothing away from the chain
        if !adding && master { warnings.append("master_removal") }
        let blindFrom: Int? = adding ? nil : (master ? group.modules.first?.n : (position < last ? position : nil))
        if blindFrom != nil && !master { warnings.append("chain_cut") }
        if !adding && !master && position < last { warnings.append("bridge_possible") }
        warnings.append("voltage_check_needed")
        let count = blindFrom.map { from in group.modules.filter { $0.n >= from }.count } ?? 0
        return ChainEffect(warnings: warnings, blindFrom: blindFrom, blindTo: blindFrom == nil ? nil : last, blindCount: count)
    }

    /// What does not match between what the person chose and what the stickers say. Nothing blocks: a sticker can be wrong or missing, so the person is told.
    public static func checkRemoval(node: String, device: String, position: Int, serial: String?, brand: String?, slot: Scanned?, battery: Scanned?) -> [String] {
        var problems: [String] = []
        if case let .slot(slotNode, slotDevice, slotPosition)? = slot {
            if slotNode != node || slotDevice != device { problems.append("slot_other_group") } else if slotPosition != position { problems.append("slot_other_position") }
        }
        if case let .battery(readBrand, readSerial)? = battery {
            if let serial, readSerial.lowercased() != serial.lowercased() { problems.append("battery_other_serial") }
            else if let brand, !brand.isEmpty, brand != "unknown", readBrand.lowercased() != brand.lowercased() { problems.append("battery_other_brand") }
        }
        return problems
    }

    /// Can the new battery be registered with what was scanned? The answer alone is not enough: its sticker has to be read, with the camera of the phone, and never typed.
    /// A serial that another battery already has (in this group, in any group, or in the book as installed or in service) is a conflict: nothing is registered.
    public static func newBatteryReady(_ scanned: Scanned?, current: [String], elsewhere: [String] = []) -> NewBattery {
        guard let scanned else { return NewBattery(ok: false, reason: "no_scan") }
        guard case let .battery(_, serial) = scanned else { return NewBattery(ok: false, reason: "not_battery") }
        if !serialSendable(serial) { return NewBattery(ok: false, reason: "unsendable") }
        if current.contains(where: { $0.lowercased() == serial.lowercased() }) { return NewBattery(ok: false, reason: "already_in_group") }
        if elsewhere.contains(where: { $0.lowercased() == serial.lowercased() }) { return NewBattery(ok: false, reason: "serial_conflict") }
        return NewBattery(ok: true, serial: serial)
    }

    /// The serials that other batteries have and that a new one must not repeat: those of every group and the ones of the book that are installed or in service, except `except`.
    public static func serialsInUse(groups: [ServiceGroup], book: [BookEntry], except: String? = nil) -> Set<String> {
        let all = groups.flatMap { $0.modules.compactMap { $0.serial } } + book.filter { $0.status != "retired" }.map { $0.serial }
        return Set(all.filter { except == nil || $0.lowercased() != except!.lowercased() })
    }

    private static func matches(_ text: String, _ pattern: String) -> Bool { text.range(of: pattern, options: .regularExpression) != nil }

    /// A serial that fits the contract: 1 to 24 of letters, digits, - and _; and the reserved prefix only as a well formed key of the owner (the prefix in capitals and something after it).
    public static func serialSendable(_ serial: String) -> Bool { matches(serial, "^[A-Za-z0-9_-]{1,24}$") && (!isReserved(serial) || isSynthetic(serial)) }
    public static func brandSendable(_ brand: String) -> Bool { matches(brand, "^[a-z0-9][a-z0-9_-]{0,31}$") }

    /// The key of the batteries that have no serial the BMS gives (ANT, CAN, Turbo Energy): the owner makes one up, it starts with the reserved prefix and travels on the sticker like a serial.
    public static let syntheticPrefix = "SYN-"
    /// Starts with the reserved prefix in any case: no real serial may.
    public static func isReserved(_ serial: String) -> Bool { String(serial.prefix(syntheticPrefix.count)).uppercased() == syntheticPrefix }
    /// A key made up by the owner: the prefix in capitals and at least one character after it.
    public static func isSynthetic(_ serial: String) -> Bool { serial.hasPrefix(syntheticPrefix) && serial.count > syntheticPrefix.count }
    public static func syntheticKey(_ text: String) -> String? {
        let body = text.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "[^A-Za-z0-9_-]+", with: "-", options: .regularExpression).trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        let key = syntheticPrefix + body
        return key.count > syntheticPrefix.count && serialSendable(key) ? key : nil
    }

    /// Seconds as "1 h 05 min" / "12 min" / "45 s".
    public static func durationText(_ seconds: Int) -> String {
        let total = max(0, seconds)
        if total < 60 { return "\(total) s" }
        let minutes = total / 60
        if minutes < 60 { return "\(minutes) min" }
        let hours = minutes / 60, days = hours / 24
        if days >= 1 { return "\(days) d \(hours % 24) h" }
        let rest = minutes % 60
        return "\(hours) h \(rest < 10 ? "0" : "")\(rest) min"
    }

    /// The reminder for a session that has gone over its time is shown on the screen, once an hour (and when it first goes over); never as an alarm or a notification of the phone.
    public static func reminderDue(_ session: ServiceSession, nowMs: Int, lastShownMs: Int?, reminderMinutes: Int = 60) -> Bool {
        if !ServicePhases.isOpen(session.phase) { return false }
        let over = session.overdue || (session.expectedS.map { $0 > 0 && session.elapsedS > $0 } ?? false)
        if !over { return false }
        guard let lastShownMs else { return true }
        return nowMs - lastShownMs >= max(reminderMinutes, 1) * 60_000
    }

    /// What a role may open: an operator may open and close the stops that bring the same battery back and the addition of one; to retire a battery (long, swap, leave retired) an administrator is needed.
    public static func casesFor(isAdmin: Bool) -> [String] { isAdmin ? ServicePhases.cases + [ServicePhases.moveOut] : ["short", "add"] }
    public static func answersAllowed(_ question: String, isAdmin: Bool) -> [String] { ServicePhases.answersFor(question).filter { isAdmin || $0 != "leave_retired" } }

    /// Search the book of batteries by serial, brand, model, place or status.
    public static func searchBook(_ book: [BookEntry], _ query: String) -> [BookEntry] {
        let words = query.lowercased().split(whereSeparator: { $0.isWhitespace }).map(String.init)
        if words.isEmpty { return book }
        return book.filter { entry in
            let hay = [entry.serial, entry.brand, entry.model, entry.node, entry.device, entry.status].compactMap { $0 }.joined(separator: " ").lowercased()
            return words.allSatisfy { hay.contains($0) }
        }
    }
}

public struct ServiceSettings: Equatable, Sendable {
    public var maxVoltageDeltaMv = 500, reminderMinutes = 60
    public var reminderOn = "screen"
    public init(maxVoltageDeltaMv: Int = 500, reminderMinutes: Int = 60, reminderOn: String = "screen") { self.maxVoltageDeltaMv = maxVoltageDeltaMv; self.reminderMinutes = reminderMinutes; self.reminderOn = reminderOn }
}

public struct ServiceSession: Equatable, Sendable, Identifiable {
    public let node: String, device: String, sessionId: String, caseName: String, phase: String, groupData: String
    public let blindFrom: Int?
    public let elapsedS: Int
    public let expectedS: Int?
    public let overdue: Bool
    public let question: String
    public let outcome: String?, by: String?
    public let atMs: Int
    public let origin: String?
    public let voltageDeltaMv: Int?
    public let voltageOver: Bool
    public let overdueS: Int?
    public let reconciled: Bool
    public let batterySerial: String?, batteryBrand: String?
    public let position: Int?
    public let masterInvolved: Bool?, bridge: Bool?
    public let warnings: [String], modulesExpected: [String]
    public let modulesSeen: [ServiceSeen]
    public let reason: String?
    /// The module is a key the owner made up (SYN-), the other half of a move, what the list says of that link, and the serials seen twice or taken somewhere else.
    public let synthetic: Bool
    public let linkSessionId: String?, linkWarning: String?
    public let serialConflict: [String]

    public var isOpen: Bool { ServicePhases.isOpen(phase) }
    public var key: String { node + "/" + device }
    public var id: String { sessionId }
}

public struct ServiceSeen: Equatable, Sendable { public let n: Int; public let serial: String }

public struct ServiceOrder: Equatable, Sendable, Identifiable {
    public let id: String, node: String, device: String, op: String, sessionId: String, state: String
    public let refusal: String?, busyBy: String?
    public let atMs: Int
    public let by: String
}

public struct ServiceBoard: Equatable, Sendable {
    public let enabled: Bool
    public let settings: ServiceSettings
    public let sessions: [ServiceSession], orders: [ServiceOrder]
    public init(enabled: Bool, settings: ServiceSettings, sessions: [ServiceSession], orders: [ServiceOrder]) { self.enabled = enabled; self.settings = settings; self.sessions = sessions; self.orders = orders }
}

public struct BookEvent: Equatable, Sendable {
    public let kind: String
    public let atMs: Int
    public let by: String?, node: String?, device: String?
    public let position: Int?
    public let reason: String?, otherSerial: String?, sessionId: String?, fromNode: String?, fromDevice: String?
}

public struct BookEntry: Equatable, Sendable, Identifiable {
    public let serial: String
    public let brand: String?, model: String?
    public let status: String
    public let node: String?, device: String?
    public let position: Int?, cycles: Int?, healthPercent: Int?
    public let events: [BookEvent]
    public let synthetic: Bool
    public var id: String { serial }
}

public enum ServiceParser {
    private static func text(_ o: JSON, _ key: String) -> String? { o[key] as? String }
    private static func whole(_ o: JSON, _ key: String) -> Int? {
        if let value = o[key] as? Int { return value }
        if let value = o[key] as? Double { return Int.clamping(value) }
        return nil
    }
    private static func strings(_ value: Any?) -> [String] { (value as? [Any])?.compactMap { $0 as? String } ?? [] }
    private static func flag(_ o: JSON, _ key: String) -> Bool? { o[key] as? Bool }

    private static func seen(_ list: [JSON]) -> [ServiceSeen] {
        var out: [ServiceSeen] = []
        for item in list { if let n = whole(item, "n"), let serial = text(item, "serial") { out.append(ServiceSeen(n: n, serial: serial)) } }
        return out
    }

    public static func settings(_ o: JSON?) -> ServiceSettings {
        guard let o else { return ServiceSettings() }
        return ServiceSettings(maxVoltageDeltaMv: whole(o, "max_voltage_delta_mv") ?? 500, reminderMinutes: whole(o, "reminder_minutes") ?? 60, reminderOn: text(o, "reminder_on") ?? "screen")
    }

    public static func session(_ o: JSON) -> ServiceSession? {
        guard let node = text(o, "node") ?? text(o, "node_id"), let device = text(o, "device"), let sessionId = text(o, "session_id"), let caseName = text(o, "case"), let phase = text(o, "phase") else { return nil }
        // the module is told by its serial (a string) in the list of the server and by an object in the state a node publishes; both are read
        var serial: String?, brand: String?, madeUp = false
        if let battery = o["battery"] as? JSON { serial = text(battery, "serial"); brand = text(battery, "brand"); madeUp = flag(battery, "synthetic") ?? false }
        else if let battery = o["battery"] as? String { serial = battery }
        if brand == nil { brand = text(o, "brand") }
        return ServiceSession(
            node: node, device: device, sessionId: sessionId, caseName: caseName, phase: phase, groupData: text(o, "group_data") ?? "reading", blindFrom: whole(o, "blind_from"),
            elapsedS: whole(o, "elapsed_s") ?? 0, expectedS: whole(o, "expected_s"), overdue: flag(o, "overdue") ?? false, question: text(o, "question") ?? "none", outcome: text(o, "outcome"), by: text(o, "by"),
            atMs: whole(o, "at_ms") ?? 0, origin: text(o, "origin"), voltageDeltaMv: whole(o, "voltage_delta_mv"), voltageOver: flag(o, "voltage_over") ?? false, overdueS: whole(o, "overdue_s"),
            reconciled: flag(o, "reconciled") ?? false, batterySerial: serial, batteryBrand: brand, position: whole(o, "position"), masterInvolved: flag(o, "master_involved"), bridge: flag(o, "bridge"),
            warnings: strings(o["warnings"]), modulesExpected: strings(o["modules_expected"]),
            modulesSeen: seen(o.objects("modules_seen")),
            reason: text(o, "reason"), synthetic: (flag(o, "synthetic") ?? false) || madeUp, linkSessionId: text(o, "link_session_id"), linkWarning: text(o, "link_warning"), serialConflict: strings(o["serial_conflict"]))
    }

    public static func order(_ o: JSON) -> ServiceOrder? {
        guard let id = text(o, "id"), let node = text(o, "node"), let device = text(o, "device"), let op = text(o, "op") else { return nil }
        return ServiceOrder(id: id, node: node, device: device, op: op, sessionId: text(o, "session_id") ?? "", state: text(o, "state") ?? "waiting", refusal: text(o, "refusal"), busyBy: text(o, "busy_by"),
                            atMs: whole(o, "at_ms") ?? 0, by: text(o, "by") ?? "")
    }

    public static func board(_ root: JSON) -> ServiceBoard {
        ServiceBoard(enabled: flag(root, "enabled") ?? false, settings: settings(root.object("settings")), sessions: root.objects("sessions").compactMap(session), orders: root.objects("orders").compactMap(order))
    }

    public static func book(_ root: JSON) -> [BookEntry] {
        root.objects("batteries").compactMap { entry in
            guard let serial = text(entry, "serial") else { return nil }
            let events = entry.objects("events").map { event in
                BookEvent(kind: text(event, "kind") ?? "note", atMs: whole(event, "at_ms") ?? 0, by: text(event, "by"), node: text(event, "node"), device: text(event, "device"), position: whole(event, "position"),
                          reason: text(event, "reason"), otherSerial: text(event, "other_serial"), sessionId: text(event, "session_id"), fromNode: text(event, "from_node"), fromDevice: text(event, "from_device"))
            }
            return BookEntry(serial: serial, brand: text(entry, "brand"), model: text(entry, "model"), status: text(entry, "status") ?? "installed", node: text(entry, "node"), device: text(entry, "device"),
                             position: whole(entry, "position"), cycles: whole(entry, "cycles"), healthPercent: whole(entry, "health_percent"), events: events, synthetic: flag(entry, "synthetic") ?? false)
        }
    }
}

/// Why an order cannot be made: the text says what is wrong (never shown to the person, the screen has its own words).
public struct ServiceOrderError: Error, Equatable { public let message: String }

/// The orders the phone gives (the body of POST /api/v1/solar/service). The server publishes them to the node; nothing is ever sent to a battery.
public enum ServiceOrders {
    private static func base(_ node: String, _ device: String, _ op: String, _ sessionId: String?) -> JSON {
        var body: JSON = ["node": node, "device": device, "op": op]
        if let sessionId { body["session_id"] = sessionId }
        return body
    }

    private static func matches(_ text: String, _ pattern: String) -> Bool { text.range(of: pattern, options: .regularExpression) != nil }

    /// `link` is the other half of a move: the move_in names its move_out (required), a move_out may name the move_in that is expected; never with another case.
    public static func start(node: String, device: String, caseName: String, expectedMinutes: Int, serial: String?, brand: String?, position: Int?, bridge: Bool = false, link: String? = nil) throws -> JSON {
        guard ServicePhases.allCases.contains(caseName) else { throw ServiceOrderError(message: "unknown case") }
        guard (1...ServicePhases.maxExpectedMinutes).contains(expectedMinutes) else { throw ServiceOrderError(message: "minutes out of range") }
        let moving = caseName == ServicePhases.moveOut || caseName == ServicePhases.moveIn
        guard link == nil || moving else { throw ServiceOrderError(message: "the link goes only with the cases of a move") }
        guard caseName != ServicePhases.moveIn || (link != nil && serial != nil && position != nil) else { throw ServiceOrderError(message: "a move_in names its move_out and the battery that comes in") }
        if let link, !matches(link, "^[0-9a-f]{16}$") { throw ServiceOrderError(message: "the link is a session id") }
        var body = base(node, device, "start", nil)
        body["case"] = caseName
        body["expected_minutes"] = expectedMinutes
        body["origin"] = "phone"
        if caseName != "add", let serial, let position {
            guard ServiceRules.serialSendable(serial) else { throw ServiceOrderError(message: "the serial does not fit the contract") }
            var battery: JSON = ["serial": serial]
            if ServiceRules.isSynthetic(serial) { battery["synthetic"] = true }   // a key the owner made up says so
            if let brand, !brand.isEmpty, brand != "unknown" {
                guard ServiceRules.brandSendable(brand) else { throw ServiceOrderError(message: "the brand does not fit the contract") }
                battery["brand"] = brand
            }
            body["battery"] = battery
            body["position"] = position
        }
        if (caseName == "long" || caseName == ServicePhases.moveOut) && bridge { body["bridge"] = true }
        if let link { body["link_session_id"] = link }
        return body
    }

    public static func step(node: String, device: String, sessionId: String, to: String) throws -> JSON {
        guard ServicePhases.stepTargets.contains(to) else { throw ServiceOrderError(message: "not a step") }
        var body = base(node, device, "step", sessionId)
        body["to"] = to
        return body
    }

    public static func close(node: String, device: String, sessionId: String) -> JSON { base(node, device, "close", sessionId) }

    public static func cancel(node: String, device: String, sessionId: String, reason: String = "cancelled from the phone") -> JSON {
        var body = base(node, device, "cancel", sessionId)
        body["reason"] = reason
        return body
    }

    public static func extend(node: String, device: String, sessionId: String, minutes: Int) throws -> JSON {
        guard (1...ServicePhases.maxExpectedMinutes).contains(minutes) else { throw ServiceOrderError(message: "minutes out of range") }
        var body = base(node, device, "extend", sessionId)
        body["add_minutes"] = minutes
        return body
    }

    /// The answer of the person; the new battery goes with the serial read from its sticker, and says so (serial_source "qr"): typing it is never enough.
    public static func answer(node: String, device: String, sessionId: String, answer: String, scanned: Scanned? = nil) throws -> JSON {
        guard ServicePhases.questionAnswers.values.contains(where: { $0.contains(answer) }) else { throw ServiceOrderError(message: "not an answer") }
        var body = base(node, device, "answer", sessionId)
        body["answer"] = answer
        if answer == "new_battery" {
            guard case let .battery(_, serial)? = scanned else { throw ServiceOrderError(message: "the new battery needs its sticker read") }
            guard ServiceRules.serialSendable(serial) else { throw ServiceOrderError(message: "the serial does not fit the contract") }
            body["serial"] = serial
            body["serial_source"] = "qr"
        }
        return body
    }
}

/// A battery that left a group in a move and has not been taken in by another one yet: its move_out is closed and the server says nobody took it in (or the second half was cancelled).
public struct PendingMove: Equatable, Sendable, Identifiable {
    public let outSessionId: String, serial: String
    public let brand: String?
    public let synthetic: Bool
    public let fromNode: String, fromDevice: String, warning: String
    public var id: String { outSessionId }
}

/// Moving a battery from a group (or node) to another is two linked sessions of the shared contract: a move_out in the group it leaves and a move_in in the group it goes to, the same serial in both,
/// the field link_session_id naming the other one. The server keeps the link, so a move survives the phone being closed: what is pending is read from the list of sessions, not kept here.
public enum ServiceMoves {
    public static func pending(_ sessions: [ServiceSession]) -> [PendingMove] {
        sessions.compactMap { session in
            guard session.caseName == ServicePhases.moveOut, session.phase == "closed", session.outcome == "moved_out", let serial = session.batterySerial,
                  let warning = session.linkWarning, warning == "no_partner" || warning == "partner_cancelled" else { return nil }
            return PendingMove(outSessionId: session.sessionId, serial: serial, brand: session.batteryBrand, synthetic: session.synthetic, fromNode: session.node, fromDevice: session.device, warning: warning)
        }
    }

    /// The move_out and the move_in that are open at this moment, found by their link (what the screen shows as one move).
    public static func halves(_ sessions: [ServiceSession]) -> [(out: ServiceSession, into: ServiceSession?)] {
        var found: [(out: ServiceSession, into: ServiceSession?)] = []
        for out in sessions where out.isOpen && out.caseName == ServicePhases.moveOut {
            let into = sessions.first { $0.caseName == ServicePhases.moveIn && ($0.linkSessionId == out.sessionId || out.linkSessionId == $0.sessionId) }
            found.append((out: out, into: into))
        }
        return found
    }

    /// The addresses of a group that are free, the next one after the last first: where a module that comes in may go (the address is on its slot's sticker).
    public static func freeAddresses(_ group: ServiceGroup) -> [Int] {
        let used = Set(group.modules.map { $0.n })
        let last = group.modules.last?.n ?? 0
        var after: [Int] = [], before: [Int] = []
        var n = last + 1
        while n <= 16 { if !used.contains(n) { after.append(n) }; n += 1 }
        n = 1
        while n <= last { if !used.contains(n) { before.append(n) }; n += 1 }
        return after + before
    }

    /// Can this battery be put into the destination: its sticker has been read and says the serial that left. Never typed.
    public static func inReady(_ move: PendingMove, _ scanned: Scanned?) -> NewBattery {
        guard let scanned else { return NewBattery(ok: false, reason: "no_scan") }
        guard case let .battery(_, serial) = scanned else { return NewBattery(ok: false, reason: "not_battery") }
        if serial.lowercased() != move.serial.lowercased() { return NewBattery(ok: false, reason: "other_battery") }
        return NewBattery(ok: true, serial: move.serial)
    }

    /// The order that opens the second half; nil when the sticker does not say the battery that left.
    public static func moveInOrder(_ move: PendingMove, toNode: String, toDevice: String, address: Int, minutes: Int, scanned: Scanned?) -> JSON? {
        guard inReady(move, scanned).ok, (1...16).contains(address) else { return nil }
        return try? ServiceOrders.start(node: toNode, device: toDevice, caseName: ServicePhases.moveIn, expectedMinutes: minutes, serial: move.serial, brand: move.brand, position: address, link: move.outSessionId)
    }
}
