// ARMOR-IOS-CONTROL - the installation of the energy accounting as the server keeps it (GET /api/v1/energy/topology and /topology/check): battery groups, inverters and their paths, what is heard and
// nobody owns, and what the inverters say of their battery against their groups. Read only: it is changed in Studio. The same rules as the Android app.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>. GPL-3.0-or-later.
import Foundation

/// A source in a place: `node/device`, or `node/device/module` for one module of a stack, with the serial number followed if the equipment moves.
public struct TopologyMember: Equatable, Sendable { public let source: String, serial: String }
public struct TopologyGroup: Equatable, Sendable {
    public let id: String, name: String
    public let inverters: [String]
    public let members: [TopologyMember]
}
/// The paths by which one machine is heard, the principal first; `prefer` names the path that answers for a magnitude (pv, load, battery, grid) instead of the first.
public struct TopologyInverter: Equatable, Sendable {
    public let id: String, name: String
    public let paths: [TopologyMember]
    public let prefer: [String: String]
}
public struct TopologySource: Equatable, Sendable { public let kind: String, source: String, name: String, serial: String }
public struct TopologyWarning: Equatable, Sendable { public let code: String, kind: String, source: String, was: String }

public struct EnergyTopologyView: Equatable, Sendable {
    /// Since when the latest saved installation counts; "" when nothing was declared.
    public let effectiveFrom: String
    public let groups: [TopologyGroup]
    public let inverters: [TopologyInverter]
    public let sources: [TopologySource]
    public let warnings: [TopologyWarning]

    /// "name · source", or the source alone when it has no name.
    public func nameOf(_ kind: String, _ source: String) -> String {
        guard let found = sources.first(where: { $0.kind == kind && $0.source == source }), !found.name.isEmpty else { return source }
        return found.name + " \u{00B7} " + source
    }

    public func groupName(_ id: String) -> String { groups.first { $0.id == id }?.name ?? id }
    public func inverterName(_ id: String) -> String { inverters.first { $0.id == id }?.name ?? id }

    /// What is heard and in no place; a module of a stack that has a place as a whole is not offered on its own (the same rule as Studio).
    public func loose() -> [TopologySource] {
        let batteries = Set(groups.flatMap { $0.members.map(\.source) })
        let paths = Set(inverters.flatMap { $0.paths.map(\.source) })
        return sources.filter { item in
            if item.kind != "battery" { return !paths.contains(item.source) }
            if batteries.contains(item.source) { return false }
            let parts = item.source.split(separator: "/")
            guard parts.count == 3 else { return true }
            let stack: String = String(parts[0]) + "/" + String(parts[1])
            return !batteries.contains(stack)
        }
    }
}

public struct EnergyCheck: Equatable, Sendable {
    public let groups: [String], inverters: [String]
    public let hoursCompared: Int
    public let groupChargeWh: Double, inverterChargeWh: Double, groupDischargeWh: Double, inverterDischargeWh: Double
    public let verdict: String
}
public struct EnergyPathCheck: Equatable, Sendable { public let inverter: String, hoursCompared: Int, hoursDisagree: Int }
public struct EnergyCheckAnswer: Equatable, Sendable {
    public let checks: [EnergyCheck]
    public let paths: [EnergyPathCheck]
}

public enum EnergyTopologyParser {
    private static func texts(_ value: Any?) -> [String] { (value as? [Any] ?? []).compactMap { $0 as? String }.filter { !$0.isEmpty } }
    private static func members(_ o: JSON, _ key: String) -> [TopologyMember] {
        o.objects(key).compactMap { m in m.str("source").isEmpty ? nil : TopologyMember(source: m.str("source"), serial: m.str("serial")) }
    }

    /// The installation, or nil when the answer has no topology (a server that answers something else).
    public static func view(_ root: JSON) -> EnergyTopologyView? {
        guard let topology = root.object("topology") else { return nil }
        let groups = topology.objects("groups").map { g in
            TopologyGroup(id: g.str("id"), name: g.str("name").isEmpty ? g.str("id") : g.str("name"), inverters: texts(g["inverters"]), members: members(g, "members"))
        }
        let inverters: [TopologyInverter] = topology.objects("inverters").map { i in
            var prefer: [String: String] = [:]
            for (key, value) in i.object("prefer") ?? [:] { if let source = value as? String, !source.isEmpty { prefer[key] = source } }
            return TopologyInverter(id: i.str("id"), name: i.str("name").isEmpty ? i.str("id") : i.str("name"), paths: members(i, "paths"), prefer: prefer)
        }
        let sources = root.objects("sources").map { TopologySource(kind: $0.str("kind"), source: $0.str("source"), name: $0.str("name"), serial: $0.str("serial")) }.filter { !$0.source.isEmpty }
        let warnings = root.objects("warnings").map { TopologyWarning(code: $0.str("code"), kind: $0.str("kind"), source: $0.str("source"), was: $0.str("was")) }.filter { !$0.source.isEmpty }
        return EnergyTopologyView(effectiveFrom: root.str("effective_from"), groups: groups, inverters: inverters, sources: sources, warnings: warnings)
    }

    public static func check(_ root: JSON) -> EnergyCheckAnswer? {
        guard root["checks"] is [Any] else { return nil }
        let checks = root.objects("checks").map { c in
            EnergyCheck(groups: texts(c["groups"]), inverters: texts(c["inverters"]), hoursCompared: c.int("hours_compared"), groupChargeWh: c.double("group_charge_wh") ?? 0,
                        inverterChargeWh: c.double("inverter_charge_wh") ?? 0, groupDischargeWh: c.double("group_discharge_wh") ?? 0, inverterDischargeWh: c.double("inverter_discharge_wh") ?? 0, verdict: c.str("verdict"))
        }
        let paths = root.objects("paths").map { EnergyPathCheck(inverter: $0.str("inverter"), hoursCompared: $0.int("hours_compared"), hoursDisagree: $0.int("hours_disagree")) }
        return EnergyCheckAnswer(checks: checks, paths: paths)
    }

    public static func warningText(_ code: String, _ t: Translator) -> String {
        switch code {
        case "unassigned": return t.tr("Detectada y sin asignar")
        case "serial_changed": return t.tr("En este sitio hay otro número de serie")
        case "moved": return t.tr("Cambió de puerto (se le sigue)")
        case "silent": return t.tr("Declarada y callada hace más de una hora")
        default: return code
        }
    }

    public static func magnitudeText(_ magnitude: String, _ t: Translator) -> String {
        switch magnitude {
        case "pv": return t.tr("Camino para los paneles")
        case "load": return t.tr("Camino para la casa")
        case "battery": return t.tr("Camino para la batería")
        case "grid": return t.tr("Camino para la red")
        default: return magnitude
        }
    }

    public static func verdictText(_ verdict: String, _ t: Translator) -> String {
        switch verdict {
        case "ok": return t.tr("cuadra")
        case "mismatch": return t.tr("no cuadra: revise la asignación")
        default: return t.tr("faltan horas completas")
        }
    }
}
