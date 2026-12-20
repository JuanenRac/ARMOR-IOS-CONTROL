// ARMOR-IOS-CONTROL - where today's widest cell gap of a battery came from, and the readings the server left out of it (the same as the Android app). Read only: the day is started again in Studio.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>. GPL-3.0-or-later.
import Foundation

/// One end of the widest gap: which module, which cell and its volts.
public struct GapEnd: Equatable, Sendable {
    public let module: Int, cell: Int
    public let volts: Double
}

/// The moment of the widest gap of the bank and its two ends.
public struct WidestGap: Equatable, Sendable {
    public let atMs: Int
    public let low: GapEnd, high: GapEnd
}

/// A reading left out of the day: an impossible voltage ("range") or a wide gap the next reading did not repeat ("unconfirmed").
public struct LeftOutReading: Equatable, Sendable {
    public let atMs: Int, module: Int
    public let cell: Int?
    public let volts: Double?, deltaV: Double?
    public let reason: String
}

public struct DayGapNote: Equatable, Sendable {
    public var widest: WidestGap? = nil
    public var leftOut: [LeftOutReading] = []
}

public enum DayGap {
    private static func end(_ o: JSON?) -> GapEnd? {
        guard let o, o.has("module"), o.has("cell"), let volts = o.double("v") else { return nil }
        return GapEnd(module: o.int("module"), cell: o.int("cell"), volts: volts)
    }

    /// Of the `day_cells` of a battery: what a server does not send is left out, never invented.
    public static func parse(_ day: JSON) -> DayGapNote {
        var note = DayGapNote()
        if let bank = day.object("bank"), let low = end(bank.object("low")), let high = end(bank.object("high")) {
            note.widest = WidestGap(atMs: bank.int("at"), low: low, high: high)
        }
        note.leftOut = day.objects("discarded").compactMap { item -> LeftOutReading? in
            guard item.has("module") else { return nil }
            return LeftOutReading(atMs: item.int("at"), module: item.int("module"), cell: item.has("cell") ? item.int("cell") : nil, volts: item.double("v"), deltaV: item.double("delta_v"), reason: item.str("reason"))
        }
        return note
    }

    private static func clock(_ atMs: Int, _ timeZone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: Date(timeIntervalSince1970: Double(atMs) / 1000))
    }

    private static func end(_ item: GapEnd, _ t: Translator) -> String {
        [t.trf("Módulo %s", String(item.module)), t.trf("Celda %s", String(item.cell)), String(format: "%.3f V", item.volts)].joined(separator: " · ")
    }

    public static func widestLine(_ widest: WidestGap, _ t: Translator, timeZone: TimeZone = .current) -> String {
        t.trf("Mayor diferencia a las %s", clock(widest.atMs, timeZone)) + ": " + end(widest.low, t) + " / " + end(widest.high, t)
    }

    public static func leftOutLine(_ item: LeftOutReading, _ t: Translator, timeZone: TimeZone = .current) -> String {
        var parts = [clock(item.atMs, timeZone), t.trf("Módulo %s", String(item.module))]
        if let cell = item.cell { parts.append(t.trf("Celda %s", String(cell))) }
        if let volts = item.volts { parts.append(String(format: "%.3f V", volts)) }
        if let delta = item.deltaV { parts.append("Δ \(Int((delta * 1000).rounded())) mV") }
        switch item.reason {
        case "range": parts.append(t.tr("tensión imposible"))
        case "unconfirmed": parts.append(t.tr("no se repitió en la lectura siguiente"))
        default: parts.append(item.reason)
        }
        return parts.joined(separator: " · ")
    }
}
