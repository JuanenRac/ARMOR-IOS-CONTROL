// ARMOR-IOS-CONTROL - the installation of the energy accounting inside the Solar screen: which batteries and inverter paths are whose, what is heard and nobody owns, and the comparison of the
// inverters with their groups; and the list of silenced batteries. Read only.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>. GPL-3.0-or-later.
import SwiftUI
import ArmorCore

struct TopologySection: View {
    @EnvironmentObject var model: AppModel
    @AppStorage("solar.topology.open") private var open = false

    var body: some View {
        Section {
            DisclosureGroup(isExpanded: $open) { if open { TopologyBody() } } label: {
                Text(model.tr("Instalación de energía: qué es de quién")).font(.subheadline.weight(.semibold))
            }
        }.listRowBackground(Theme.surface)
    }
}

private struct TopologyBody: View {
    @EnvironmentObject var model: AppModel
    @State private var data: EnergyTopologyView?
    @State private var unavailable = false
    @State private var check: EnergyCheckAnswer?
    @State private var failed = false

    private func small(_ text: String) -> some View { Text(text).font(.caption).foregroundColor(Theme.muted) }
    private func title(_ text: String) -> some View { Text(text).font(.subheadline.weight(.semibold)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            small(model.tr("Solo lectura. La instalación se cambia en Studio."))
            if let data {
                installation(data)
                Button(model.tr("Comparar inversores y grupos (7 días)")) { compare() }.buttonStyle(.borderless)
                if failed { Text(model.tr("El servidor no responde sobre la instalación. Un servidor anterior no la tiene.")).font(.caption).foregroundColor(Theme.amber) }
                if let check { comparison(data, check) }
            } else if unavailable {
                Text(model.tr("El servidor no responde sobre la instalación. Un servidor anterior no la tiene.")).font(.caption).foregroundColor(Theme.amber)
            } else {
                small(model.tr("Leyendo…"))
            }
        }
        .task {
            guard let origin = model.activeOrigin else { return }
            if let read = try? await model.controller.api.energyTopology(origin) { data = read } else { unavailable = true }
        }
    }

    private func compare() {
        guard let origin = model.activeOrigin else { return }
        Task {
            failed = false
            if let read = try? await model.controller.api.energyCheck(origin) { check = read } else { check = nil; failed = true }
        }
    }

    @ViewBuilder private func installation(_ data: EnergyTopologyView) -> some View {
        small(data.effectiveFrom.isEmpty ? model.tr("Aún no hay nada declarado: todo está sin asignar.") : model.trf("La última configuración guardada cuenta desde %s.", EnergyMath.periodLabel(data.effectiveFrom, step: "1h")))
        ForEach(Array(data.warnings.enumerated()), id: \.offset) { _, warning in
            Text(warningLine(data, warning)).font(.caption).foregroundColor(Theme.amber)
        }
        if !data.inverters.isEmpty { title(model.tr("Inversores")) }
        ForEach(Array(data.inverters.enumerated()), id: \.offset) { _, inverter in inverterBlock(data, inverter) }
        if !data.groups.isEmpty { title(model.tr("Grupos de baterías")) }
        ForEach(Array(data.groups.enumerated()), id: \.offset) { _, group in groupBlock(data, group) }
        title(model.tr("Detectadas sin asignar"))
        let loose = data.loose()
        if loose.isEmpty { small(model.tr("Todas las fuentes detectadas tienen su sitio.")) }
        ForEach(Array(loose.enumerated()), id: \.offset) { _, item in
            small(looseLine(data, item))
        }
    }

    private func bracket(_ text: String) -> String { text.isEmpty ? "" : " (" + text + ")" }

    private func warningLine(_ data: EnergyTopologyView, _ warning: TopologyWarning) -> String {
        let what: String = EnergyTopologyParser.warningText(warning.code, model.translator)
        return what + ": " + data.nameOf(warning.kind, warning.source) + bracket(warning.was)
    }

    private func looseLine(_ data: EnergyTopologyView, _ item: TopologySource) -> String {
        let kind: String = item.kind == "battery" ? model.tr("Batería") : model.tr("Camino de inversor")
        return kind + " " + data.nameOf(item.kind, item.source) + bracket(item.serial)
    }

    private func inverterBlock(_ data: EnergyTopologyView, _ inverter: TopologyInverter) -> some View {
        VStack(alignment: .leading) {
            Text(inverter.name).font(.footnote)
            ForEach(Array(inverter.paths.enumerated()), id: \.offset) { index, path in
                small(data.nameOf("inverter", path.source) + " \u{00B7} " + (index == 0 ? model.tr("camino principal") : model.tr("camino de respaldo")))
            }
            ForEach(inverter.prefer.keys.sorted(), id: \.self) { magnitude in
                small(EnergyTopologyParser.magnitudeText(magnitude, model.translator) + ": " + data.nameOf("inverter", inverter.prefer[magnitude] ?? ""))
            }
        }
    }

    private func groupBlock(_ data: EnergyTopologyView, _ group: TopologyGroup) -> some View {
        VStack(alignment: .leading) {
            Text(group.name).font(.footnote)
            ForEach(Array(group.members.enumerated()), id: \.offset) { _, member in
                small(data.nameOf("battery", member.source) + bracket(member.serial))
            }
            ForEach(group.inverters, id: \.self) { id in small(model.trf("Trabaja con %s", data.inverterName(id))) }
        }
    }

    @ViewBuilder private func comparison(_ data: EnergyTopologyView, _ answer: EnergyCheckAnswer) -> some View {
        if answer.checks.isEmpty && answer.paths.isEmpty { small(model.tr("No hay nada que comparar: ningún grupo trabaja con un inversor ni hay inversor con dos caminos.")) }
        ForEach(Array(answer.checks.enumerated()), id: \.offset) { _, item in checkBlock(data, item) }
        ForEach(Array(answer.paths.enumerated()), id: \.offset) { _, item in
            small(model.trf("Horas en que discreparon los caminos de %s: %s de %s.", data.inverterName(item.inverter), item.hoursDisagree, item.hoursCompared))
        }
    }

    private func checkBlock(_ data: EnergyTopologyView, _ item: EnergyCheck) -> some View {
        let groups: String = item.groups.map { data.groupName($0) }.joined(separator: ", ")
        let inverters: String = item.inverters.map { data.inverterName($0) }.joined(separator: ", ")
        let charge: String = EnergyMath.format(item.groupChargeWh, "Wh") + " / " + EnergyMath.format(item.inverterChargeWh, "Wh")
        let discharge: String = EnergyMath.format(item.groupDischargeWh, "Wh") + " / " + EnergyMath.format(item.inverterDischargeWh, "Wh")
        let verdict: String = EnergyTopologyParser.verdictText(item.verdict, model.translator)
        return VStack(alignment: .leading) {
            Text(groups + " \u{00B7} " + inverters).font(.footnote)
            small(model.tr("Horas comparadas") + ": " + String(item.hoursCompared))
            small(model.tr("Energía cargada") + ": " + charge)
            small(model.tr("Energía descargada") + ": " + discharge)
            Text(model.tr("Resultado") + ": " + verdict).font(.caption).foregroundColor(item.verdict == "mismatch" ? Theme.danger : .white)
        }
    }
}

/// The batteries and modules a person silenced, with the name of the equipment when it is on the screen. Read only: they are silenced in Studio.
struct SilencedSection: View {
    @EnvironmentObject var model: AppModel
    let silenced: [SilencedBattery]
    let devices: [SolarDevice]

    private func name(_ id: String) -> String {
        let parts = id.split(separator: "/").map(String.init)
        let found = devices.first { parts.count >= 2 && $0.nodeId == parts[0] && $0.device == parts[1] }?.name ?? id
        return parts.count == 3 ? found + " \u{00B7} " + model.trf("Módulo %s", parts[2]) : found
    }

    var body: some View {
        Section(header: Text(model.tr("Baterías silenciadas"))) {
            ForEach(Array(silenced.enumerated()), id: \.offset) { _, item in
                VStack(alignment: .leading) {
                    Text(name(item.id)).font(.footnote)
                    Text(model.trf("desde %s, por %s", EnergyMath.periodLabel(item.since, step: "1h"), item.by)).font(.caption2).foregroundColor(Theme.muted)
                }
            }
        }.listRowBackground(Theme.surface)
    }
}
