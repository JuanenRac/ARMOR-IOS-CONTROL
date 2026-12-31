// ARMOR-IOS-CONTROL - solar inverters and batteries: what the server reports, its parsing and its wording. The same reading as the Android app.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>. GPL-3.0-or-later.
import Foundation

/// The sums the server makes over the equipment that is reporting (a device that has gone quiet is left out of them).
public struct SolarTotals: Equatable, Sendable {
    public var inverters = 0
    public var batteries = 0
    public var stale = 0
    public var pvW = 0.0
    public var loadW = 0.0
    /// Positive while the batteries charge, negative while they discharge; nil when nothing reports it.
    public var batteryW: Double?
    public var socPercent: Int?
    public var capacityAh: Double?
    public var fullCapacityAh: Double?
    public var energyKwh: Double?
    public var gridPresent = false
    public var mode: String?
    /// Some stack counts a battery that has not said its full capacity as the others: the capacity is approximate.
    public var fullEstimated = false
    public init() {}
}

/// One inverter of a parallel system, as the one on the node's port reports it.
public struct SolarUnit: Equatable, Sendable {
    public let unit: Int
    public let mode: String
    public let serial: String
    public let faultCode: String
    public let outW: Double?
    public let loadPercent: Double?
    public let batteryV: Double?
}

public struct SolarInverterReading: Equatable, Sendable {
    public let mode: String
    public let gridV: Double?, gridHz: Double?, outV: Double?, outHz: Double?, outVa: Double?, outW: Double?, loadPercent: Double?
    public let batteryV: Double?, batteryA: Double?, batteryPercent: Double?, pvV: Double?, pvA: Double?, pvW: Double?, heatsinkC: Double?
    public let acCharging: Bool, pvCharging: Bool, loadOn: Bool
    public let warnings: [String]
    /// A second PV input (pvW is already the sum of both) and, for a parallel system, the units the node reads and the total power of the system.
    public let pv2V: Double?, pv2A: Double?, pv2W: Double?
    public let units: [SolarUnit]
    public let totalOutW: Double?
    /// Who made it ("" when not known) and whether its protocol or model tells it instead of the equipment.
    public var manufacturer: String = "", manufacturerDeduced: Bool = false
    /// The configured output source priority (utility_first, solar_first, sbu); "" when the unit did not say.
    public var outputPriority: String = ""
    /// The energy the inverter counts itself; nil when it said none.
    public var energy: EnergyCounters? = nil
    /// Everything else the unit tells (its settings, factory values, options, the battery it hears), as titled rows.
    public var details: [DetailSection] = []
    /// The finer mode the unit reports (bypass, charging, hybrid, eco, battery_test), "" when it says no more, and its output current when it says it.
    public var reportedMode: String = "", outA: Double? = nil
    /// What the unit measures of the grid (gridW positive while taking from it) and of its battery, and a third panel input.
    public var gridA: Double? = nil, gridW: Double? = nil, batteryW: Double? = nil, pv3V: Double? = nil, pv3A: Double? = nil, pv3W: Double? = nil
    /// The panel current is the power over the voltage: the protocol has none.
    public var pvACalculated: Bool = false
    /// Which way the power flows at the grid (import, export, idle; "" when not told), the phases of a three-phase unit and whether the owner wrote the maker on the node.
    public var gridDirection: String = "", phases: [SolarPhase] = [], manufacturerConfigured: Bool = false
    /// The required numbers the unit does not have: read as nil (shown as —), never as 0.
    public var notReported: [String] = []
}

/// A temperature sensor of a module: bms, cells (label 1-5...), mos, ambient or probe, its reading and the battery's own word for it.
public struct TemperatureSensor: Equatable, Sendable {
    public let kind: String, label: String, celsius: Double, state: String
}

/// The hardware of a module as the shared rules tell it from its model and serial number (always deduced, never what the battery said).
public struct ModuleHardware: Equatable, Sendable {
    public var year: Int? = nil, plant: String = "", revision: String = "", board: String = "", part: String = "", cellsSeries: Int? = nil
}

/// The energy an inverter counts, in watt-hours: of its panels and of its load, today, this month, this year and in all.
public struct EnergyCounters: Equatable, Sendable {
    public var pvTodayWh: Double? = nil, pvMonthWh: Double? = nil, pvYearWh: Double? = nil, pvTotalWh: Double? = nil
    public var loadTodayWh: Double? = nil, loadMonthWh: Double? = nil, loadYearWh: Double? = nil, loadTotalWh: Double? = nil
}

/// What the first battery of a Pylontech stack says of the whole stack, with the limits it recommends.
public struct StackSays: Equatable, Sendable {
    public var socPercent: Int? = nil, healthPercent: Int? = nil, modulesAsleep: Int? = nil
    public var chargeVoltageV: Double? = nil, chargeCurrentA: Double? = nil, dischargeVoltageV: Double? = nil, dischargeCurrentA: Double? = nil
}

/// A state of a battery module or of one of its cells (from 0) that is not the normal one, with the battery's own word.
public struct BatteryState: Equatable, Sendable {
    public let column: String, word: String
    public let cell: Int?
    public init(column: String, word: String, cell: Int? = nil) { self.column = column; self.word = word; self.cell = cell }
    /// 1 a notice (High, Low and the like: not an alarm), 2 a protection or an alarm (a word never seen included), 3 a fault of the battery's electronics.
    public var level: Int {
        if word == "SysError" { return 3 }
        return column != "system" && ["High", "Low", "COCAlm", "DOCAlm"].contains(word) ? 1 : 2
    }
}

/// One battery module of a stack; a BMS is one module.
public struct SolarModule: Equatable, Sendable {
    public let number: Int
    public let present: Bool
    public let voltageV: Double?, currentA: Double?, temperatureC: Double?
    public let socPercent: Int?
    public let state: String
    public let cellsV: [Double]
    public let temperaturesC: [Double]
    public let capacityAh: Double?, fullCapacityAh: Double?
    public let cycles: Int?, healthPercent: Int?
    /// The counters of the module's life by the console's own name (bat_ov_times ...); what they mean is not official.
    public let counters: [String: Int]
    /// What the module says about itself: its model (a stack may mix models), the versions of its board and software, its cells, the current it allows each way and its console's speed.
    public let model: String, boardVersion: String, mainSoftVersion: String, softVersion: String
    public let cellCount: Int?
    public let maxChargeA: Double?, maxDischargeA: Double?
    public let consoleBaud: Int?
    /// The state of health of each cell, in cell order, and the cells (0-based) the battery's console does not call Normal.
    public let sohCounts: [Int], sohAbnormal: [Int]
    /// From the console's info: the serial number (private data, never written to a log), the Board, the chip the node tells from them ("older", "newer", "tm4c123" or "unknown") and the other lines.
    public let serial: String, board: String, chip: String, specification: String, bootVersion: String, commVersion: String, releaseDate: String
    public var manufacturer: String = "", manufacturerDeduced: Bool = false
    /// What the battery says is not normal, and the cells (0-based) it does not read: they come as 0 V and are a fault, not a voltage.
    public var states: [BatteryState] = []
    public var cellsUnread: [Int] = []
    /// The figures the node read as impossible and left out of this reading.
    public var leftOut: [String] = []
    /// The cells (0-based) its BMS says it is balancing; empty when none or when the battery does not say which.
    public var cellsBalancing: [Int] = []
    /// Every temperature sensor with what it measures, and the module's own lowest and highest cell temperature.
    public var sensors: [TemperatureSensor] = []
    public var temperatureLowC: Double? = nil, temperatureHighC: Double? = nil
    /// What the shared rules tell from the model and the serial number; nil when nothing.
    public var hardware: ModuleHardware? = nil
    /// The node port whose console it answers on, the date it was made and the date and time of its own clock.
    public var consolePort: Int? = nil, manufactureDate: String = "", batteryTime: String = "", manufacturerConfigured: Bool = false
}

/// One phase of a three-phase inverter: only what it said of it.
public struct SolarPhase: Equatable, Sendable {
    public let number: Int
    public let voltageV: Double?, currentA: Double?, va: Double?
}

/// The voltages of a cell the node's port warns and alarms at.
public struct PortCellLimits: Equatable, Sendable {
    public let lowAlarmV: Double, lowWarnV: Double, highWarnV: Double, highAlarmV: Double
}

/// An entry of a battery's event log: the protection fields are the console's own words (a number and a mnemonic), never decoded.
public struct SolarEvent: Equatable, Sendable {
    public let index: Int
    public let time: String, voltageState: String, powerEvents: String, batteryEvents: String, systemFault: String
    public var baseState: String = "", currentState: String = "", temperatureState: String = "", coulombState: String = ""
}

/// An entry of the log with the module it belongs to and the moment (milliseconds since 1970) the server saw it.
public struct LoggedEvent: Equatable, Sendable {
    public let module: Int
    public let seenAt: Int
    public let event: SolarEvent
}

public struct SolarBatteryReading: Equatable, Sendable {
    public let modules: Int
    public let model: String, state: String
    public let voltageV: Double?, currentA: Double?, temperatureMinC: Double?, temperatureMaxC: Double?, cellMinV: Double?, cellMaxV: Double?
    public let socPercent: Int?
    public let alarm: Bool
    public let capacityAh: Double?, fullCapacityAh: Double?, energyKwh: Double?
    public let cycles: Int?
    public let stack: [SolarModule]
    public let healthPercent: Int?
    /// `fullCapacityAh` counts a battery that has not said its own as the others.
    public let fullEstimated: Bool
    public var manufacturer: String = "", manufacturerDeduced: Bool = false
    public var stackSays: StackSays? = nil
    /// The switches of the BMS and what the first battery counts of the stack, as rows.
    public var details: [DetailRow] = []
    /// The numbers of the batteries that stopped answering, and how many the node counts out.
    public var absent: [Int] = []
    public var modulesAbsent = 0
    /// What the shared rules say is wrong with the mix of modules (cells_mismatch, family_mismatch, master_older, voltage_mismatch).
    public var mixNotes: [String] = []
    /// The chemistry of the node's port (lfp, lto, li-ion; "" when it is the usual one and not told), its nominal voltage and its cell limits.
    public var chemistry: String = "", nominalV: Int? = nil, cellLimits: PortCellLimits? = nil, manufacturerConfigured: Bool = false
    /// Watts at the battery: positive while charging.
    public var powerW: Double? { if let voltageV, let currentA { return voltageV * currentA }; return nil }
}

/// The lowest and the highest cell of a module today, with the cell number and the moment (milliseconds since 1970), and the widest gap of the module.
public struct ModuleDayCells: Equatable, Sendable {
    public let number: Int
    public let minV: Double, maxV: Double
    public let minCell: Int, maxCell: Int
    public let minAt: Int, maxAt: Int
    public let deltaV: Double
}

/// What the server kept of the cells of a battery today (its own day): per module, and the widest gap of the whole bank.
public struct DayCells: Equatable, Sendable {
    public let modules: [ModuleDayCells]
    public let bankDeltaV: Double
    public var note: DayGapNote = DayGapNote()
}

/// A piece of equipment that has reported: exactly one of `inverter` and `battery` is set.
public struct SolarDevice: Equatable, Sendable, Identifiable {
    public let nodeId: String, device: String, name: String, model: String
    public let stale: Bool, example: Bool
    public let receivedAt: String
    public let inverter: SolarInverterReading?
    public let battery: SolarBatteryReading?
    public let dayCells: DayCells?
    public let events: [LoggedEvent]
    public var id: String { nodeId + "/" + device }
    public var isInverter: Bool { inverter != nil }
}

/// Equipment an operator declared in Studio that no gateway node has reported yet.
public struct SolarWaiting: Equatable, Sendable, Identifiable {
    public let nodeId: String, device: String, name: String, kind: String, model: String
    public var id: String { nodeId + "/" + device }
}

public struct SolarOverview: Equatable, Sendable {
    public var devices: [SolarDevice] = []
    public var waiting: [SolarWaiting] = []
    public var totals = SolarTotals()
    public init() {}
    public var isEmpty: Bool { devices.isEmpty && waiting.isEmpty }
}

public enum SolarParser {
    private static func numbers(_ list: Any?) -> [Double] { (list as? [Any])?.compactMap { ($0 as? Double) ?? ($0 as? Int).map { Double($0) } } ?? [] }
    private static func whole(_ json: JSON, _ key: String) -> Int? { json.double(key).map { Int.clamping($0.rounded()) } }
    private static func strings(_ list: Any?) -> [String] { (list as? [Any])?.compactMap { $0 as? String }.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty } ?? [] }
    private static func ints(_ list: Any?) -> [Int] { numbers(list).map { Int.clamping($0) }.filter { $0 >= 0 } }

    public static func overview(_ root: JSON) -> SolarOverview {
        var out = SolarOverview()
        out.devices = root.objects("devices").compactMap(device)
        out.waiting = root.objects("waiting").compactMap(waiting)
        if let sums = root.object("totals") { out.totals = totals(sums) }
        // as the server's sums: a quiet stack is left out, and an example only counts while nothing real is there
        let stacks = out.devices.filter { $0.battery != nil }
        let real = stacks.filter { !$0.example }
        out.totals.fullEstimated = (real.isEmpty ? stacks : real).contains { !$0.stale && $0.battery?.fullEstimated == true }
        return out
    }

    /// The full capacity to take for a battery that has not said its own: that of the others of the stack, only when every one that said it said the same and no two batteries name
    /// different models. nil: nothing is assumed. The node and the server count the same way; an older node does not.
    public static func sharedCapacity(_ present: [SolarModule]) -> Double? {
        let models = Set(present.map { $0.model }.filter { !$0.isEmpty })
        let said = present.compactMap { $0.fullCapacityAh }
        guard models.count <= 1, let first = said.first, said.allSatisfy({ abs($0 - first) <= 0.005 }) else { return nil }
        return first
    }

    public static func totals(_ json: JSON) -> SolarTotals {
        var t = SolarTotals()
        t.inverters = json.int("inverters"); t.batteries = json.int("batteries"); t.stale = json.int("stale")
        t.pvW = json.double("pv_w") ?? 0; t.loadW = json.double("load_w") ?? 0; t.batteryW = json.double("battery_w"); t.socPercent = whole(json, "soc_percent")
        t.capacityAh = json.double("capacity_ah"); t.fullCapacityAh = json.double("full_capacity_ah"); t.energyKwh = json.double("energy_kwh")
        t.gridPresent = json.bool("grid_present")
        t.mode = json.has("mode") ? json.str("mode") : nil
        return t
    }

    private static func waiting(_ json: JSON) -> SolarWaiting? {
        let node = json.str("node_id"), device = json.str("device")
        if node.isEmpty || device.isEmpty { return nil }
        let name = json.str("name")
        return SolarWaiting(nodeId: node, device: device, name: name.isEmpty ? device : name, kind: json.str("kind"), model: json.str("model"))
    }

    public static func device(_ json: JSON) -> SolarDevice? {
        let node = json.str("node_id"), device = json.str("device")
        guard let reading = json.object("reading"), !node.isEmpty, !device.isEmpty else { return nil }
        let registered = json.object("registered")
        let registeredName = registered?.str("name") ?? ""
        let name = registeredName.isEmpty ? device : registeredName
        let model = registered?.str("model") ?? ""
        func make(_ inverter: SolarInverterReading?, _ battery: SolarBatteryReading?) -> SolarDevice {
            SolarDevice(nodeId: node, device: device, name: name, model: model, stale: json.bool("stale"), example: json.bool("example"), receivedAt: json.str("received_at"), inverter: inverter, battery: battery,
                        dayCells: battery != nil ? dayCells(json.object("day_cells")) : nil, events: battery != nil ? events(json.objects("events")) : [])
        }
        switch json.str("kind") {
        case "inverter": return make(inverter(reading), nil)
        case "battery": return make(nil, battery(reading))
        default: return nil
        }
    }

    private static func events(_ list: [JSON]) -> [LoggedEvent] {
        list.compactMap { item -> LoggedEvent? in
            guard let e = item.object("event") else { return nil }
            let module = item.has("n") ? item.int("n", -1) : -1
            if module < 1 || e.str("time").isEmpty { return nil }
            return LoggedEvent(module: module, seenAt: item.int("seen_at"), event: SolarEvent(index: e.int("index"), time: e.str("time"), voltageState: e.str("voltage_state"), powerEvents: e.str("power_events"),
                                                                                              batteryEvents: e.str("battery_events"), systemFault: e.str("system_fault"), baseState: e.str("base_state"), currentState: e.str("current_state"),
                                                                                              temperatureState: e.str("temperature_state"), coulombState: e.str("coulomb_state")))
        }
    }

    private static func dayCells(_ d: JSON?) -> DayCells? {
        guard let d else { return nil }
        let modules: [ModuleDayCells] = d.objects("modules").compactMap { m -> ModuleDayCells? in
            guard let low = m.object("min"), let high = m.object("max"), let minV = low.double("v"), let maxV = high.double("v") else { return nil }
            return ModuleDayCells(number: m.int("n"), minV: minV, maxV: maxV, minCell: low.int("cell"), maxCell: high.int("cell"), minAt: low.int("at"), maxAt: high.int("at"), deltaV: m.double("delta_v") ?? (maxV - minV))
        }
        return DayCells(modules: modules, bankDeltaV: d.double("bank_delta_v") ?? 0, note: DayGap.parse(d))
    }

    private static let requiredNumbers: Set<String> = ["grid_v", "grid_hz", "out_v", "out_hz", "out_va", "out_w", "load_percent", "battery_v", "battery_a", "battery_percent", "pv_v", "pv_a", "pv_w", "heatsink_c"]

    private static func inverter(_ json: JSON) -> SolarInverterReading {
        // what the unit does not have is taken out before it is read: it is then nil, so "—", and never a 0 that looks measured
        let notReported = strings(json["not_reported"]).filter { requiredNumbers.contains($0) }
        var r = json
        for name in notReported { r.removeValue(forKey: name) }
        var reading = inverterOf(r)
        let finer = r.str("reported_mode")
        reading.reportedMode = ["bypass", "charging", "hybrid", "eco", "battery_test"].contains(finer) ? finer : ""
        reading.outA = r.double("out_a"); reading.gridA = r.double("grid_a"); reading.gridW = r.double("grid_w"); reading.batteryW = r.double("battery_w")
        reading.pv3V = r.double("pv3_v"); reading.pv3A = r.double("pv3_a"); reading.pv3W = r.double("pv3_w")
        reading.pvACalculated = r.str("pv_a_source") == "calculated"
        reading.notReported = notReported
        return reading
    }

    private static func inverterOf(_ r: JSON) -> SolarInverterReading {
        let mode = r.str("mode", "unknown")
        let units = r.objects("units").map { SolarUnit(unit: $0.int("unit"), mode: $0.str("mode", "unknown"), serial: $0.str("serial"), faultCode: $0.str("fault_code"), outW: $0.double("out_w"), loadPercent: $0.double("load_percent"), batteryV: $0.double("battery_v")) }
        var reading = SolarInverterReading(mode: mode, gridV: r.double("grid_v"), gridHz: r.double("grid_hz"), outV: r.double("out_v"), outHz: r.double("out_hz"), outVa: r.double("out_va"), outW: r.double("out_w"), loadPercent: r.double("load_percent"),
                                    batteryV: r.double("battery_v"), batteryA: r.double("battery_a"), batteryPercent: r.double("battery_percent"), pvV: r.double("pv_v"), pvA: r.double("pv_a"), pvW: r.double("pv_w"), heatsinkC: r.double("heatsink_c"),
                                    acCharging: r.bool("ac_charging"), pvCharging: r.bool("pv_charging"), loadOn: r.bool("load_on"), warnings: strings(r["warnings"]),
                                    pv2V: r.double("pv2_v"), pv2A: r.double("pv2_a"), pv2W: r.double("pv2_w"), units: units, totalOutW: r.double("total_out_w"),
                                    manufacturer: r.str("manufacturer"), manufacturerDeduced: r.str("manufacturer_source") == "deduced", outputPriority: r.object("ratings")?.str("output_priority") ?? "", energy: energy(r), details: SolarDetail.inverter(r))
        reading.gridDirection = ["import", "export", "idle"].contains(r.str("grid_direction")) ? r.str("grid_direction") : ""
        reading.phases = r.objects("phases").map { SolarPhase(number: $0.int("n"), voltageV: $0.double("voltage_v"), currentA: $0.double("current_a"), va: $0.double("va")) }.filter { (1...3).contains($0.number) }
        reading.manufacturerConfigured = r.str("manufacturer_source") == "configured"
        return reading
    }

    private static func energy(_ r: JSON) -> EnergyCounters? {
        let e = r.object("energy")
        let counters = EnergyCounters(pvTodayWh: e?.double("pv_today_wh"), pvMonthWh: e?.double("pv_month_wh"), pvYearWh: e?.double("pv_year_wh"), pvTotalWh: r.double("pv_energy_total_wh"),
                                      loadTodayWh: e?.double("load_today_wh"), loadMonthWh: e?.double("load_month_wh"), loadYearWh: e?.double("load_year_wh"), loadTotalWh: e?.double("load_total_wh"))
        return counters == EnergyCounters() ? nil : counters
    }

    private static func stackSays(_ s: JSON?) -> StackSays? {
        guard let s else { return nil }
        let says = StackSays(socPercent: whole(s, "soc_percent"), healthPercent: whole(s, "health_percent"), modulesAsleep: whole(s, "modules_sleep"),
                             chargeVoltageV: s.double("charge_voltage_v"), chargeCurrentA: s.double("charge_current_a"),
                             dischargeVoltageV: s.double("discharge_voltage_v"), dischargeCurrentA: s.double("discharge_current_a"))
        return says == StackSays() ? nil : says
    }

    private static func module(_ m: JSON) -> SolarModule {
        var module = moduleOf(m)
        module.sensors = m.objects("temperature_sensors").compactMap { s -> TemperatureSensor? in
            guard let c = s.double("c"), ["bms", "cells", "mos", "ambient", "probe"].contains(s.str("kind")) else { return nil }
            return TemperatureSensor(kind: s.str("kind"), label: s.str("label"), celsius: c, state: s.str("state"))
        }
        module.temperatureLowC = m.double("temperature_low_c")
        module.temperatureHighC = m.double("temperature_high_c")
        module.consolePort = whole(m, "console_port").flatMap { (1...10).contains($0) ? $0 : nil }
        module.manufactureDate = m.str("manufacture_date")
        module.batteryTime = m.str("battery_time")
        module.manufacturerConfigured = m.str("manufacturer_source") == "configured"
        if let h = m.object("hardware") {
            module.hardware = ModuleHardware(year: whole(h, "year"), plant: h.str("plant"), revision: h.str("revision"), board: h.str("board"), part: h.str("part"), cellsSeries: whole(h, "cells_series"))
        }
        return module
    }

    private static func moduleOf(_ m: JSON) -> SolarModule {
        var counters: [String: Int] = [:]
        for (key, value) in (m.object("counters") ?? [:]) {
            if let number = (value as? Int) ?? (value as? Double).map({ Int.clamping($0) }), number >= 0 { counters[key] = number }
        }
        return SolarModule(number: m.int("n"), present: m.bool("present"), voltageV: m.double("voltage_v"), currentA: m.double("current_a"), temperatureC: m.double("temperature_c"), socPercent: whole(m, "soc_percent"), state: m.str("state"),
                           cellsV: numbers(m["cells_v"]), temperaturesC: numbers(m["temperatures_c"]), capacityAh: m.double("capacity_ah"), fullCapacityAh: m.double("full_capacity_ah"), cycles: whole(m, "cycles"),
                           healthPercent: whole(m, "health_percent"), counters: counters, model: m.str("model"), boardVersion: m.str("board_version"), mainSoftVersion: m.str("main_soft_version"), softVersion: m.str("soft_version"),
                           cellCount: whole(m, "cell_count"), maxChargeA: m.double("max_charge_a"), maxDischargeA: m.double("max_discharge_a"), consoleBaud: whole(m, "console_baud"),
                           sohCounts: ints(m["soh_counts"]), sohAbnormal: ints(m["soh_abnormal"]),
                           serial: m.str("serial"), board: m.str("board"), chip: m.str("chip"), specification: m.str("specification"), bootVersion: m.str("boot_version"), commVersion: m.str("comm_version"), releaseDate: m.str("release_date"),
                           manufacturer: m.str("manufacturer"), manufacturerDeduced: m.str("manufacturer_source") == "deduced",
                           states: m.objects("flags").compactMap { flag in
                               let word = flag.str("word")
                               return word.isEmpty ? nil : BatteryState(column: flag.str("column"), word: word, cell: whole(flag, "cell"))
                           },
                           cellsUnread: ints(m["cells_unread"]),
                           leftOut: (m["left_out"] as? [Any] ?? []).compactMap { $0 as? String },
                           cellsBalancing: ints(m["cells_balancing"]))
    }

    private static func battery(_ r: JSON) -> SolarBatteryReading {
        let stack = r.objects("stack").map(module).filter { $0.present }
        let each: Double? = stack.contains { $0.fullCapacityAh == nil } ? sharedCapacity(stack) : nil
        let full: Double? = each.map { $0 * Double(stack.count) } ?? r.double("full_capacity_ah")
        var reading = SolarBatteryReading(modules: r.int("modules"), model: r.str("model"), state: r.str("state"), voltageV: r.double("voltage_v"), currentA: r.double("current_a"), temperatureMinC: r.double("temperature_min_c"),
                            temperatureMaxC: r.double("temperature_max_c"), cellMinV: r.double("cell_min_v"), cellMaxV: r.double("cell_max_v"), socPercent: whole(r, "soc_percent"), alarm: r.bool("alarm"),
                            capacityAh: r.double("capacity_ah"), fullCapacityAh: full, energyKwh: r.double("energy_kwh"), cycles: whole(r, "cycles"),
                            stack: stack, healthPercent: whole(r, "health_percent"), fullEstimated: each != nil,
                            manufacturer: r.str("manufacturer"), manufacturerDeduced: r.str("manufacturer_source") == "deduced", stackSays: stackSays(r.object("bms_system")),
                            details: SolarDetail.battery(r), absent: SolarDetail.absent(r), modulesAbsent: r.int("modules_absent"))
        reading.chemistry = ["lfp", "lto", "li-ion"].contains(r.str("chemistry")) ? r.str("chemistry") : ""
        reading.nominalV = whole(r, "nominal_v")
        if let l = r.object("cell_limits"), let lowAlarm = l.double("low_alarm_v"), let lowWarn = l.double("low_warn_v"), let highWarn = l.double("high_warn_v"), let highAlarm = l.double("high_alarm_v"), highAlarm > lowAlarm {
            reading.cellLimits = PortCellLimits(lowAlarmV: lowAlarm, lowWarnV: lowWarn, highWarnV: highWarn, highAlarmV: highAlarm)
        }
        reading.manufacturerConfigured = r.str("manufacturer_source") == "configured"
        reading.mixNotes = strings(r["mix_notes"]).filter { ["cells_mismatch", "family_mismatch", "master_older", "voltage_mismatch"].contains($0) }
        return reading
    }
}

/// The wording and the numbers of solar equipment. The source phrases are Spanish, as everywhere in the app (the translator gives them in the language chosen).
public enum SolarText {
    /// The counters of protections and errors: above zero they are worth a look (the same list the server tells a rise of).
    public static let severeCounters: Set<String> = [
        "lifealarm_times", "bat_ov_times", "bat_hv_times", "bat_uv_times", "input_ov_times", "pwr_ov_times", "pwr_hv_times", "pwr_uv_times", "coc_times", "coc2_times", "doc_times", "doc2_times",
        "sc_times", "cot_times", "dot_times", "bmicerr_times", "system_error_times",
    ]
    private static let acronyms: Set<String> = ["ov", "hv", "lv", "uv", "coc", "coc2", "doc", "doc2", "sc", "coca", "doca", "cot", "cut", "dot", "dut", "cht", "clt", "dht", "dlt", "ht", "lt", "slp", "rv", "bmicerr"]

    /// "bat_ov_times" -> "Bat OV Times": the name as the battery's console prints it.
    public static func counterLabel(_ key: String) -> String {
        key.split(separator: "_", omittingEmptySubsequences: false).map { word -> String in
            let w = String(word)
            return acronyms.contains(w) ? w.uppercased() : w.prefix(1).uppercased() + w.dropFirst()
        }.joined(separator: " ")
    }

    /// The protection counters of a module that are above zero, as "Bat OV Times 755 · COC Times 1"; empty when there are none.
    public static func raisedCounters(_ counters: [String: Int]) -> String {
        counters.filter { severeCounters.contains($0.key) && $0.value > 0 }.sorted { $0.key < $1.key }.map { counterLabel($0.key) + " " + String($0.value) }.joined(separator: " · ")
    }

    private static func letters(_ model: String) -> String { String(model.uppercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) }) }

    /// How new a model is, from the model a module reports: 1 the older ones, 2 the C, UP and US5000 models, 0 a model nobody knows.
    public static func generation(_ model: String) -> Int {
        let name = letters(model)
        if ["US2000", "US2000B", "US2000BPLUS", "US2000PLUS", "US2KBPL", "US3000"].contains(name) { return 1 }
        if ["US2000C", "US3000C", "US5000", "US5000B", "UP2500", "UP5000"].contains(name) { return 2 }
        return 0
    }

    /// What the makers' manuals say about mixing models in a group: the master (module 1) is the newest model, from the 9th module on only the C, UP and US5000 models are accepted, and a 24 V model
    /// (UP2500) does not share a group with 48 V ones. A warning (a code with the modules it is about), never a block; a model nobody knows is not judged.
    public static func composition(_ stack: [SolarModule]) -> [(code: String, modules: [Int])] {
        let known = stack.filter { $0.present && !$0.model.isEmpty }
        var out: [(code: String, modules: [Int])] = []
        let beyond = known.filter { $0.number >= 9 && generation($0.model) == 1 }.map(\.number)
        if !beyond.isEmpty { out.append(("beyond8", beyond)) }
        if let master = known.first(where: { $0.number == 1 }), generation(master.model) > 0 {
            let newer = known.filter { $0.number != 1 && generation($0.model) > generation(master.model) }.map(\.number)
            if !newer.isEmpty { out.append(("master", newer)) }
        }
        let small = known.filter { letters($0.model) == "UP2500" }
        let big = known.filter { letters($0.model) != "UP2500" && generation($0.model) > 0 }
        if !small.isEmpty && !big.isEmpty { out.append(("voltage", small.map(\.number))) }
        return out
    }

    /// The warning of `composition` in words.
    public static func compositionText(_ code: String, _ t: Translator) -> String {
        switch code {
        case "beyond8": return t.tr("A partir del 9.º módulo solo se admiten modelos C, UP y US5000; estos son modelos antiguos:")
        case "master": return t.tr("El maestro (módulo 1) debería ser el modelo más nuevo del grupo, pero hay un modelo más nuevo entre los esclavos:")
        default: return t.tr("Un modelo de 24 V (UP2500) no puede compartir grupo con modelos de 48 V:")
        }
    }

    /// The cells (counted from 1, as a person counts them) the battery's console calls abnormal in its state of health.
    public static func abnormalCells(_ module: SolarModule) -> [Int] { module.sohAbnormal.map { $0 + 1 } }

    /// "3.312 V (celda 5, 14:02)": a cell extreme of the day as a line; the time is the phone's own clock.
    public static func reach(volts: Double, cell: Int, atMs: Int, cellWord: String, timeZone: TimeZone = .current) -> String {
        let clock = DateFormatter()
        clock.locale = Locale(identifier: "en_US_POSIX")
        clock.timeZone = timeZone
        clock.dateFormat = "HH:mm"
        let time = clock.string(from: Date(timeIntervalSince1970: Double(atMs) / 1000))
        return String(format: "%.3f V", volts) + " (" + cellWord + " " + String(cell) + ", " + time + ")"
    }

    public static func mode(_ mode: String?, _ t: Translator) -> String {
        switch mode {
        case "power_on": return t.tr("Arrancando")
        case "standby": return t.tr("En espera")
        case "line": return t.tr("Con la red")
        case "battery": return t.tr("Con la batería")
        case "fault": return t.tr("Avería")
        case "power_saving": return t.tr("Ahorro de energía")
        case "shutdown": return t.tr("Apagado")
        default: return t.tr("Sin dato")
        }
    }

    /// The finer mode the inverter reports, in words; "" when it says none.
    public static func reportedMode(_ mode: String, _ t: Translator) -> String {
        switch mode {
        case "bypass": return t.tr("Bypass")
        case "charging": return t.tr("Cargando")
        case "hybrid": return t.tr("Híbrido")
        case "eco": return t.tr("Eco")
        case "battery_test": return t.tr("Prueba de batería")
        default: return ""
        }
    }

    /// The name of a temperature sensor: what it measures and its label ("Celdas 1-5").
    public static func sensorName(_ sensor: TemperatureSensor, _ t: Translator) -> String {
        let kind: String
        switch sensor.kind {
        case "bms": kind = t.tr("Placa BMS")
        case "cells": kind = t.tr("Celdas")
        case "mos": kind = t.tr("MOS")
        case "ambient": kind = t.tr("Ambiente")
        default: kind = t.tr("Sonda")
        }
        return sensor.label.isEmpty ? kind : kind + " " + sensor.label
    }

    /// The hardware the shared rules tell, as one line (only what is known).
    public static func hardware(_ h: ModuleHardware, _ t: Translator) -> String {
        var parts: [String] = []
        if let year = h.year { parts.append(t.trf("año %s", year)) }
        if !h.plant.isEmpty { parts.append(t.trf("planta %s", h.plant)) }
        if !h.revision.isEmpty { parts.append(t.trf("revisión %s", h.revision)) }
        if !h.board.isEmpty { parts.append(t.trf("placa %s", h.board)) }
        if !h.part.isEmpty { parts.append(t.trf("chip %s", h.part)) }
        if let cells = h.cellsSeries { parts.append(t.trf("%s celdas en serie", cells)) }
        return parts.joined(separator: " · ")
    }

    /// What is wrong with the mix of a stack, in words.
    public static func mixNote(_ note: String, _ t: Translator) -> String {
        switch note {
        case "cells_mismatch": return t.tr("Módulos con distinto número de celdas en serie")
        case "family_mismatch": return t.tr("Familias que no deben compartir pila")
        case "master_older": return t.tr("La maestra es más antigua que otro módulo")
        default: return t.tr("Módulos de 24 V y 48 V juntos")
        }
    }

    public static func batteryState(_ state: String?, _ t: Translator) -> String {
        switch state {
        case "charging": return t.tr("Cargando")
        case "discharging": return t.tr("Descargando")
        case "idle": return t.tr("En reposo")
        default: return t.tr("Sin dato")
        }
    }

    /// The names of the models the server's catalogue lists (brands are the same in every language). An unknown model is its own identifier.
    private static let models: [String: String] = [
        "voltronic": "Voltronic", "mpp-solar": "MPP Solar", "axpert-vm-ii": "Voltronic Axpert VM II", "axpert-vm-iii": "Voltronic Axpert VM III",
        "axpert-mks": "Voltronic Axpert MKS / MKS II", "axpert-mks-iv": "Voltronic Axpert MKS IV / MKS V", "axpert-king": "Voltronic Axpert King",
        "pip-ms": "MPP Solar PIP MS / MSD / MSE / MSX", "pip-hs": "MPP Solar PIP HS / HSE / LV", "pip-gk": "MPP Solar PIP-GK / MK",
        "easun-isolar": "EASun iSolar SMG II / SMH II", "must-ph18": "Must PV18 / PH18", "revo-vm-iii": "Revo VM III / Revo II",
        "infinisolar-v": "MPP Solar InfiniSolar V", "lv5048-hybrid": "MPP Solar LV5048 Hybrid / LV6048", "sungoldpower": "SunGoldPower SPH / SPF",
        "pylontech-us2000": "Pylontech US2000", "pylontech-us2000c": "Pylontech US2000C", "pylontech-us2000b-plus": "Pylontech US2000B Plus",
        "pylontech-us2kbpl": "Pylontech US2KBPL", "pylontech-us3000": "Pylontech US3000", "pylontech-us3000c": "Pylontech US3000C",
        "pylontech-us5000": "Pylontech US5000", "pylontech-up2500": "Pylontech UP2500", "pylontech-up5000": "Pylontech UP5000",
        "pylontech-force-l1": "Pylontech Force L1", "pylontech-force-l2": "Pylontech Force L2", "pytes-e-box": "Pytes E-Box 48100R", "ant-bms": "ANT-BMS",
    ]

    public static func model(_ model: String) -> String {
        if model == "other" || model.isEmpty { return "" }
        if let known = models[model] { return known }
        if let range = model.range(of: #"^ant-bms-(\d{1,2})s-(\d{2,3})a$"#, options: .regularExpression) {
            let parts = model[range].split(separator: "-")
            if parts.count == 4, let cells = Int(parts[2].dropLast()), let amps = Int(parts[3].dropLast()) { return "ANT-BMS \(cells)S · \(amps) A" }
        }
        return model
    }

    /// A warning name of the inverter ("line_fail") as words.
    public static func warning(_ name: String) -> String { name.replacingOccurrences(of: "_", with: " ") }

    public static func watts(_ value: Double?) -> String {
        guard let value else { return "—" }
        return abs(value) >= 1000 ? String(format: "%.2f kW", value / 1000) : String(format: "%.0f W", value)
    }
    public static func volts(_ value: Double?, _ digits: Int = 1) -> String { value.map { String(format: "%.\(digits)f V", $0) } ?? "—" }
    public static func amps(_ value: Double?, _ digits: Int = 1) -> String { value.map { String(format: "%.\(digits)f A", $0) } ?? "—" }
    public static func percent(_ value: Double?) -> String { value.map { "\(Int.clamping($0.rounded())) %" } ?? "—" }
    public static func percent(_ value: Int?) -> String { value.map { "\($0) %" } ?? "—" }
    public static func hertz(_ value: Double?) -> String { value.map { String(format: "%.1f Hz", $0) } ?? "—" }
    public static func celsius(_ value: Double?) -> String { value.map { String(format: "%.0f °C", $0) } ?? "—" }
    public static func ah(_ value: Double?) -> String { value.map { String(format: "%.1f Ah", $0) } ?? "—" }
    public static func cell(_ value: Double) -> String { String(format: "%.3f", value) }

    public static func kwh(_ wattHours: Double) -> String { String(format: "%.1f kWh", wattHours / 1000) }

    /// "hoy 1.2 kWh · este mes 30.0 kWh": only the periods that were said; nil when none was.
    public static func periods(_ today: Double?, _ month: Double?, _ year: Double?, _ total: Double?, _ t: Translator) -> String? {
        let said = [today.map { t.trf("hoy %s", kwh($0)) }, month.map { t.trf("este mes %s", kwh($0)) }, year.map { t.trf("este año %s", kwh($0)) }, total.map { t.trf("en total %s", kwh($0)) }].compactMap { $0 }
        return said.isEmpty ? nil : said.joined(separator: " · ")
    }

    public static func stackFigures(_ says: StackSays, _ t: Translator) -> String? {
        let said = [says.socPercent.map { t.trf("estado de carga %s", percent($0)) }, says.healthPercent.map { t.trf("salud %s", percent($0)) }].compactMap { $0 }
        return said.isEmpty ? nil : said.joined(separator: " · ")
    }

    public static func stackLimits(_ says: StackSays, _ t: Translator) -> String? {
        func limit(_ v: Double?, _ a: Double?) -> String? {
            let parts = [v.map { Self.volts($0) }, a.map { Self.amps($0) }].compactMap { $0 }
            return parts.isEmpty ? nil : parts.joined(separator: ", ")
        }
        let said = [limit(says.chargeVoltageV, says.chargeCurrentA).map { t.trf("al cargar %s", $0) },
                    limit(says.dischargeVoltageV, says.dischargeCurrentA).map { t.trf("al descargar %s", $0) }].compactMap { $0 }
        return said.isEmpty ? nil : said.joined(separator: " · ")
    }

    /// What the batteries do as one short phrase: "Cargando · 340 W".
    public static func batteryFlow(_ watts: Double?, _ t: Translator) -> String {
        guard let watts else { return t.tr("Sin dato") }
        if watts > 20 { return t.trf("Cargando · %s", Self.watts(watts)) }
        if watts < -20 { return t.trf("Descargando · %s", Self.watts(-watts)) }
        return t.tr("En reposo")
    }

    /// The summary line the Status screen shows under the Solar card: "2.40 kW de sol · 1.18 kW de consumo", or the batteries alone when there is no inverter.
    public static func summary(_ totals: SolarTotals, _ t: Translator) -> String {
        if totals.inverters == 0 { return t.trf("Baterías: %s", batteryFlow(totals.batteryW, t)) }
        return t.trf("%s de sol · %s de consumo", watts(totals.pvW), watts(totals.loadW))
    }

    /// The spread between the highest and the lowest cell, in millivolts: the number that tells an unbalanced pack.
    public static func cellSpreadMv(_ cells: [Double]) -> Int? {
        guard cells.count >= 2, let high = cells.max(), let low = cells.min() else { return nil }
        return Int.clamping(((high - low) * 1000).rounded())
    }

    /// The color class of a state of charge for the screens: "alert" under 20 %, "warn" under 40 %, "ok" above, "none" without a reading.
    public static func socLevel(_ percent: Int?) -> String {
        guard let percent else { return "none" }
        return percent < 20 ? "alert" : percent < 40 ? "warn" : "ok"
    }
}
