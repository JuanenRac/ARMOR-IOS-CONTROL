// ARMOR-IOS-CONTROL - what the server says of the solar equipment beyond the readings: the cell gap at the last full charges (GET /api/v1/solar/full-charges), the state of the reader of an
// inverter's Wi-Fi dongle (GET /api/v1/solar/dongle) and how long a battery has left, worked out on the phone from what it reports. Read only; the same rules as the Android app.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>. GPL-3.0-or-later.
import Foundation

/// One full charge of a battery stack: when it ended (milliseconds since 1970), how many minutes were looked at and the mean and widest gap between its cells in them, in millivolts.
public struct FullCharge: Equatable, Sendable {
    public let endedMs: Int, minutes: Int, meanGapMv: Int, maxGapMv: Int
}

/// A dongle the reader knows; `heardSecondsAgo` is nil when it has not been heard.
public struct DongleLink: Equatable, Sendable {
    public let address: String, device: String
    public let connected: Bool, ready: Bool
    public let heardSecondsAgo: Int?
}

/// `off`, `not_listening` (with the reason) or `listening`; `refusedAddress` is the last address that was turned away.
public struct DongleStatus: Equatable, Sendable {
    public let state: String, reason: String, listen: String
    public let dongles: [DongleLink]
    public let refusedAddress: String?
}

/// A battery stack (`node/device`) or one module of it (`node/device/module`) that a person silenced, since when and who.
public struct SilencedBattery: Equatable, Sendable { public let id: String, since: String, by: String }

public struct SolarExtras: Equatable, Sendable {
    public var silenced: [SilencedBattery] = []
    public var fullCharges: [String: [FullCharge]] = [:]
    public var dongle: DongleStatus?
    public init(fullCharges: [String: [FullCharge]] = [:], dongle: DongleStatus? = nil) {
        self.fullCharges = fullCharges
        self.dongle = dongle
    }
}

public enum SolarExtraParser {
    /// The batteries (`node/device`) with their last full charges, the oldest first; a malformed entry is left out.
    public static func fullCharges(_ root: JSON) -> [String: [FullCharge]] {
        var out: [String: [FullCharge]] = [:]
        for item in root.objects("batteries") {
            let id = item.str("id")
            let parsed: [FullCharge] = item.objects("charges").compactMap { c in
                guard c.has("ended_ms"), c.has("mean_gap_mv"), c.has("max_gap_mv") else { return nil }
                return FullCharge(endedMs: c.int("ended_ms"), minutes: c.int("minutes"), meanGapMv: c.int("mean_gap_mv"), maxGapMv: c.int("max_gap_mv"))
            }
            if !id.isEmpty && !parsed.isEmpty { out[id] = parsed }
        }
        return out
    }

    /// The silenced batteries of GET /api/v1/solar/battery-notices; an entry without an id is left out.
    public static func silenced(_ root: JSON) -> [SilencedBattery] {
        root.objects("silenced").compactMap { item in item.str("id").isEmpty ? nil : SilencedBattery(id: item.str("id"), since: item.str("since"), by: item.str("by")) }
    }

    public static func dongle(_ root: JSON) -> DongleStatus? {
        let state = root.str("state")
        guard ["off", "not_listening", "listening"].contains(state) else { return nil }
        let links = root.objects("dongles").map { d in
            DongleLink(address: d.str("address"), device: d.str("device"), connected: d.bool("connected"), ready: d.bool("ready"), heardSecondsAgo: d.has("heard_s_ago") ? d.int("heard_s_ago") : nil)
        }
        let refused = root.object("refused")?.str("address") ?? ""
        return DongleStatus(state: state, reason: root.str("reason"), listen: root.str("listen"), dongles: links, refusedAddress: refused.isEmpty ? nil : refused)
    }

    /// The reader's state in words: "Escuchando · 1 conectados", "No escucha: sin fichero de dongles". Nil while it is off (nothing to say).
    public static func dongleText(_ status: DongleStatus, _ t: Translator) -> String? {
        switch status.state {
        case "listening":
            let linked = status.dongles.filter { $0.connected }.count
            var text = t.tr("Escuchando") + " \u{00B7} " + t.trf("%s conectados", linked)
            if let refused = status.refusedAddress { text += " \u{00B7} " + t.trf("última dirección rechazada: %s", refused) }
            return text
        case "not_listening":
            let why: String
            switch status.reason {
            case "no_file": why = t.tr("sin fichero de dongles")
            case "file_not_json", "file_refused": why = t.tr("fichero de dongles rechazado")
            case "cannot_listen": why = t.tr("no puede abrir el puerto")
            default: why = t.tr("sin datos")
            }
            return t.tr("No escucha") + ": " + why
        default: return nil
        }
    }

    /// How long a battery takes to be full (charging) or empty (discharging) at the current of now, in minutes; nil while it rests or when it does not say its charge. An estimate.
    public static func timeLeft(_ reading: SolarBatteryReading) -> (toFull: Bool, minutes: Int)? {
        guard let current = reading.currentA, let left = reading.capacityAh, abs(current) >= 0.5 else { return nil }
        if current > 0 {
            guard let full = reading.fullCapacityAh, full > left else { return nil }
            return (true, Int(((full - left) / current * 60).rounded()))
        }
        guard left > 0 else { return nil }
        return (false, Int((left / -current * 60).rounded()))
    }

    /// "2 h 05 min".
    public static func duration(_ minutes: Int) -> String { String(format: "%d h %02d min", minutes / 60, minutes % 60) }
}
