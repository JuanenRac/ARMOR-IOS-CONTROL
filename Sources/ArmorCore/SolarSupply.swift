// What an inverter reading says about its AC side, its panel fields and where the house is fed from. Derived on the phone from the reading, never sent by the node; shown only, nothing is written to an inverter.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
public enum HouseSupply: Equatable, Sendable { case grid, solar, solarBattery, battery, off, unknown }

public struct PvField: Equatable, Sendable {
    public let field: Int
    public let volts: Double?, amps: Double?, watts: Double?
}

public enum SolarSupply {
    /// Marks the phrases of this file for the translation tables.
    private static func tr(_ es: String) -> String { es }

    /// A unit with no AC side (a charge controller, a shunt) tells zero, or nothing, for all four.
    public static func hasAcSide(_ r: SolarInverterReading) -> Bool {
        [r.gridV, r.gridHz, r.outV, r.outHz].contains { ($0 ?? 0) != 0 }
    }

    /// Where the house is fed from; the first rule that applies wins.
    public static func house(_ r: SolarInverterReading, stale: Bool) -> HouseSupply {
        if stale || ["", "unknown", "fault"].contains(r.mode) { return .unknown }
        if ["standby", "power_on", "shutdown"].contains(r.mode) || !r.loadOn { return .off }
        if !hasAcSide(r) { return .unknown }
        if r.mode == "line" { return .grid }
        if let out = r.outV, out < 50 { return .off }
        if (r.pvW ?? 0) <= 20 { return .battery }
        return (r.batteryA ?? 0) < -1 ? .solarBattery : .solar
    }

    /// The phrase of a supply, to translate; a dash when it cannot be told.
    public static func phrase(_ supply: HouseSupply) -> String {
        switch supply {
        case .grid: return tr("Red (bypass)")
        case .solar: return tr("Solar")
        case .solarBattery: return tr("Solar y batería")
        case .battery: return tr("Batería")
        case .off: return tr("Salida apagada")
        case .unknown: return "—"
        }
    }

    /// The mode as the inverter reports it: the finer one when the reading has one the app knows, else the common one.
    public static func shownMode(_ r: SolarInverterReading) -> String {
        ["bypass", "charging", "hybrid", "eco", "battery_test"].contains(r.reportedMode) ? r.reportedMode : r.mode
    }

    /// The output current and whether it is approximate (apparent power over voltage, when the unit gives none); nil when it cannot be told.
    public static func outputAmps(_ r: SolarInverterReading) -> (amps: Double, approximate: Bool)? {
        if !hasAcSide(r) { return nil }
        if let amps = r.outA { return (amps, false) }
        guard let volts = r.outV, let va = r.outVa, volts >= 50, !(va == 0 && (r.outW ?? 0) > 0) else { return nil }
        return (va / volts, true)
    }

    /// Output volts, amperes and hertz in one line; a dash for a unit with no AC side.
    public static func outputText(_ r: SolarInverterReading) -> String {
        if !hasAcSide(r) { return "—" }
        let amps = outputAmps(r).map { ($0.approximate ? "≈ " : "") + SolarText.amps($0.amps) } ?? "-- A"
        return SolarText.volts(r.outV) + " · " + amps + " · " + SolarText.hertz(r.outHz)
    }

    /// One entry per panel field: the second exists only when the reading names its voltage. pvW is the sum of both.
    public static func pvFields(_ r: SolarInverterReading) -> [PvField] {
        let second = r.pv2V != nil
        let first = PvField(field: 1, volts: r.pvV, amps: r.pvA, watts: r.pvW.map { max(0, $0 - (second ? r.pv2W ?? 0 : 0)) })
        return second ? [first, PvField(field: 2, volts: r.pv2V, amps: r.pv2A, watts: r.pv2W)] : [first]
    }
}
