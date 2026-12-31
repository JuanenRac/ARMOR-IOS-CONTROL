// What an inverter reading says about its AC side, its panel fields and where the house is fed from. Derived on the phone from the reading, never sent by the node; shown only, nothing is written to an inverter.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>. GPL-3.0-or-later.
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

    /// One entry per panel field: the second and the third exist only when the reading names their voltage. pvW is the sum of all.
    public static func pvFields(_ r: SolarInverterReading) -> [PvField] {
        let second = r.pv2V != nil
        let third = r.pv3V != nil
        let others = (second ? r.pv2W ?? 0 : 0) + (third ? r.pv3W ?? 0 : 0)
        var fields = [PvField(field: 1, volts: r.pvV, amps: r.pvA, watts: r.pvW.map { max(0, $0 - others) })]
        if second { fields.append(PvField(field: 2, volts: r.pv2V, amps: r.pv2A, watts: r.pv2W)) }
        if third { fields.append(PvField(field: 3, volts: r.pv3V, amps: r.pv3A, watts: r.pv3W)) }
        return fields
    }
}
