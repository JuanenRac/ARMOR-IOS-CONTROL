// ARMOR-IOS-CONTROL - the energy accounting inside the Solar screen: what a battery, an inverter or a grid meter took and gave, period by period, against the period before, with how much of it
// readings covered and where each figure comes from. Read only; it is asked of the server only while its section is open.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>. GPL-3.0-or-later.
import SwiftUI
import ArmorCore

struct EnergySection: View {
    @EnvironmentObject var model: AppModel
    @AppStorage("solar.energy.open") private var open = false

    var body: some View {
        Section {
            DisclosureGroup(isExpanded: $open) { if open { EnergyBody() } } label: {
                Text(model.tr("Contabilidad de energía")).font(.subheadline.weight(.semibold))
            }
        }.listRowBackground(Theme.surface)
    }
}

private struct EnergyKey: Hashable {
    let value: String, range: String, step: String, compare: Bool
}

private struct EnergyBody: View {
    @EnvironmentObject var model: AppModel
    @State private var subjects: [EnergySubject]?
    @State private var topology: EnergyTopologyView?
    @State private var unavailable = false
    @State private var selected = ""
    @State private var rangeId = "24h"
    @State private var stepId = ""
    @State private var compare = true
    @State private var answer: EnergyAnswer?
    @State private var failed = false

    private var choices: [(value: String, kind: String, subject: String)] { EnergyMath.choices(subjects ?? [], topology: topology) }
    private var range: EnergyMath.EnergyRange { EnergyMath.ranges.first { $0.id == rangeId } ?? EnergyMath.ranges[2] }
    private var step: String { EnergyMath.stepsFor(range).contains(stepId) ? stepId : range.step }
    private var current: (value: String, kind: String, subject: String)? { choices.first { $0.value == selected } ?? choices.first }

    private func label(_ item: (value: String, kind: String, subject: String)) -> String {
        EnergyMath.choiceLabel(kind: item.kind, subject: item.subject, subjects: subjects ?? [], topology: topology, model.translator)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(model.tr("Lo que se tomó y se entregó, hora a hora, según lo registró el servidor. No es un contador de facturación: cada cifra dice de dónde sale y un silencio queda como hueco.")).font(.caption).foregroundColor(Theme.muted)
            if unavailable {
                Text(model.tr("El servidor no responde a la contabilidad de energía. Un servidor anterior no la tiene.")).font(.caption).foregroundColor(Theme.amber)
            } else if subjects == nil {
                Text(model.tr("Leyendo…")).font(.caption).foregroundColor(Theme.muted)
            } else if choices.isEmpty {
                Text(model.tr("Aún no se ha registrado nada. Empieza con las primeras lecturas reales.")).font(.caption).foregroundColor(Theme.muted)
            } else {
                Picker(model.tr("Qué"), selection: Binding(get: { current?.value ?? "" }, set: { selected = $0 })) {
                    ForEach(Array(choices.enumerated()), id: \.offset) { _, item in Text(label(item)).tag(item.value) }
                }
                Picker(model.tr("Intervalo"), selection: Binding(get: { rangeId }, set: { rangeId = $0; stepId = "" })) {
                    ForEach(EnergyMath.ranges, id: \.id) { item in Text(EnergyMath.rangeLabel(item.id, model.translator)).tag(item.id) }
                }
                Picker(model.tr("Paso"), selection: Binding(get: { step }, set: { stepId = $0 })) {
                    ForEach(EnergyMath.stepsFor(range), id: \.self) { item in Text(EnergyMath.stepLabel(item, model.translator)).tag(item) }
                }
                Toggle(model.tr("Comparar con el periodo anterior"), isOn: $compare).font(.footnote)
                if failed {
                    Text(model.tr("El servidor no respondió a esta consulta. Prueba un intervalo más corto o un paso mayor.")).font(.caption).foregroundColor(Theme.amber)
                } else if let answer {
                    EnergyResult(answer: answer)
                } else {
                    Text(model.tr("Leyendo…")).font(.caption).foregroundColor(Theme.muted)
                }
            }
        }
        .task {
            // asked again while the section is open: a server that did not answer once may answer later
            while !Task.isCancelled {
                if let origin = model.activeOrigin, let read = try? await model.controller.api.energySubjects(origin) {
                    // an older server has no installation to declare: the sources are still offered
                    topology = try? await model.controller.api.energyTopology(origin)
                    subjects = read; unavailable = false
                    return
                }
                unavailable = true
                try? await Task.sleep(nanoseconds: 10_000_000_000)
            }
        }
        .task(id: EnergyKey(value: current?.value ?? "", range: rangeId, step: step, compare: compare)) {
            guard let origin = model.activeOrigin, let item = current else { return }
            failed = false; answer = nil   // the figures of the earlier choice are not shown under the new one
            let now = Int(Date().timeIntervalSince1970 * 1000)
            let query = EnergyQuery(kind: item.kind, subject: item.subject, step: step, fromMs: now - range.ms, toMs: now, compare: compare)
            if let read = try? await model.controller.api.energyHistory(origin, query: query) { answer = read } else { answer = nil; failed = true }
        }
    }
}

private struct EnergyResult: View {
    @EnvironmentObject var model: AppModel
    let answer: EnergyAnswer

    private var rows: [(key: String, unit: String, now: Double?, before: Double?)] {
        let fields = (EnergyMath.fields[answer.kind] ?? []).map { (key: $0.key, unit: $0.unit, now: answer.series.totals[$0.key], before: answer.previous?.totals[$0.key]) }
        let extras = EnergyMath.extras.map { (key: $0.key, unit: $0.unit, now: answer.extras[$0.key], before: Double?.none) }
        return (fields + extras).filter { $0.now != nil || $0.before != nil }
    }

    var body: some View {
        let series = answer.series
        VStack(alignment: .leading, spacing: 6) {
            Text(model.tr("Cubierto por lecturas") + ": " + String(format: "%.0f %%", series.coveragePct)).font(.caption).foregroundColor(Theme.muted)
            if series.partial { Text(model.tr("Parcial: lo que falta no está en las sumas.")).font(.caption).foregroundColor(Theme.amber) }
            if let first = series.buckets.first, let last = series.buckets.last {
                Canvas { context, size in
                    let layout = EnergyMath.layout(kind: answer.kind, buckets: series.buckets, width: size.width, height: size.height)
                    var line = Path()
                    line.move(to: CGPoint(x: 0, y: layout.zero)); line.addLine(to: CGPoint(x: size.width, y: layout.zero))
                    context.stroke(line, with: .color(Theme.muted.opacity(0.5)), lineWidth: 1)
                    for bar in layout.bars {
                        for segment in bar.segments {
                            let rect = CGRect(x: bar.x, y: segment.y, width: bar.width, height: segment.height)
                            context.fill(Path(rect), with: .color(Color(red: Double((segment.color >> 16) & 0xFF) / 255, green: Double((segment.color >> 8) & 0xFF) / 255, blue: Double(segment.color & 0xFF) / 255)))
                        }
                    }
                }
                .frame(height: 160)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.muted.opacity(0.4), lineWidth: 1))
                .accessibilityLabel(model.tr("Lo entregado (sobre la línea) y lo tomado (debajo) en cada periodo"))
                HStack {
                    Text(EnergyMath.periodLabel(first.start, step: answer.step)).font(.caption2).foregroundColor(Theme.muted)
                    Spacer()
                    Text(EnergyMath.periodLabel(last.start, step: answer.step)).font(.caption2).foregroundColor(Theme.muted)
                }
                if let sides = EnergyMath.bars[answer.kind] {
                    ForEach(Array((sides.up + sides.down).enumerated()), id: \.offset) { _, item in
                        HStack(spacing: 6) {
                            Rectangle().fill(Color(red: Double((item.color >> 16) & 0xFF) / 255, green: Double((item.color >> 8) & 0xFF) / 255, blue: Double(item.color & 0xFF) / 255)).frame(width: 10, height: 10)
                            Text(EnergyMath.fieldLabel(item.key, model.translator)).font(.caption2).foregroundColor(Theme.muted)
                        }
                    }
                }
            }
            if answer.kind == "inverter" {
                Text(model.tr("El inversor no informa de la potencia de red: su consumo de red es una estimación y lo vertido a la red solo se conoce por un contador de red.")).font(.caption2).foregroundColor(Theme.muted)
            }
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                VStack(alignment: .leading, spacing: 1) {
                    Text(EnergyMath.fieldLabel(row.key, model.translator)).font(.footnote).foregroundColor(Theme.muted)
                    HStack(spacing: 10) {
                        Text(EnergyMath.format(row.now, row.unit)).font(.subheadline.weight(.semibold))
                        if answer.previous != nil, let before = row.before {
                            Text(model.tr("Periodo anterior") + " " + EnergyMath.format(before, row.unit)).font(.caption2).foregroundColor(Theme.muted)
                            if let change = EnergyMath.changePct(row.now, before) { Text(String(format: "%+d %%", change)).font(.caption2).foregroundColor(Theme.muted) }
                        }
                    }
                    if let basis = EnergyMath.basisLabel(answer.basis[row.key], model.translator) {
                        Text(model.tr("Origen del dato") + ": " + basis).font(.caption2).foregroundColor(Theme.muted)
                    }
                }
            }
        }
    }
}
