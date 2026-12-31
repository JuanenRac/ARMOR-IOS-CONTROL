// ARMOR-IOS-CONTROL - the detail of one alarm: what happened, where, when, and every fact it carries with its label in the language of the person.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>. GPL-3.0-or-later.
import SwiftUI
import ArmorCore

struct AlarmDetailView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    let alarm: Alarm
    /// Taking the false-alarm mark back asks first.
    @State private var askUnmark = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if let quiet = alarm.quiet, !AlarmPolicy.isElectronicsFault(alarm.code) { Text(BatteryMark.text(quiet, model.translator)).font(.footnote).foregroundColor(Theme.amber) }
                    line(model.tr("Gravedad"), AlarmText.severityLabel(alarm.severity, model.translator))
                    line(model.tr("Origen"), alarm.sourceId)
                    line(model.tr("Hora"), TimeText.full(alarm.raisedAt))
                    line(model.tr("Estado"), alarm.acknowledged ? model.tr("confirmada") : model.tr("Sin confirmar"))
                    if alarm.falseAlarm == true { line(model.tr("Falsa alarma"), model.tr("sí")) }
                    // what the alarm means and what to check, from the table every client shares; nothing when the code has none
                    if let help = AlarmFacts.help(alarm.code, model.translator.language) { Text(help).font(.footnote).accessibilityLabel(help) }
                }
                if model.state.facts.can(CapabilityAction.operate) {
                    Section {
                        Button(alarm.falseAlarm == true ? model.tr("No fue falsa alarma") : model.tr("Marcar como falsa alarma")) {
                            if alarm.falseAlarm == true { askUnmark = true } else { mark(true) }
                        }
                    }.listRowBackground(Theme.surface)
                }
                if model.state.facts.canChange, let screen = handlingScreen {
                    Section { screen }.listRowBackground(Theme.surface)
                }
                Section {
                    let facts = AlarmFacts.rows(alarm.detail, model.translator)
                    if facts.isEmpty { Text(model.tr("Esta alarma no trae más detalles.")).foregroundColor(Theme.muted) }
                    // a fact the table does not know is shown with its key as it came: nothing is hidden
                    ForEach(facts, id: \.key) { fact in line(fact.label, fact.value) }
                } header: {
                    Text(model.tr("Detalles")).accessibilityAddTraits(.isHeader)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle(AlarmText.text(alarm.code, model.translator))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(model.tr("Cerrar")) { dismiss() } }
            }
            .confirmationDialog(model.tr("¿Quitar la marca de falsa alarma? El resumen del día volverá a contarla como real."), isPresented: $askUnmark, titleVisibility: .visible) {
                Button(model.tr("No fue falsa alarma")) { mark(nil) }
                Button(model.tr("Cancelar"), role: .cancel) {}
            }
        }
    }

    /// The screen that handles this alarm, when the app has one for it: solar equipment opens the inverters or the batteries, an electrical node the electrical screen.
    private var handlingScreen: AnyView? {
        switch AlarmRoute.of(alarm) {
        case .solar: return AnyView(NavigationLink(model.tr("Solar")) { SolarView() })
        case .batteries: return AnyView(NavigationLink(model.tr("Mantenimiento de baterías")) { BatteryView() })
        case .batteryService: return AnyView(NavigationLink(model.tr("Modo mantenimiento de baterías")) { BatteryServiceView() })
        case .electrical: return AnyView(NavigationLink(model.tr("Eléctrica")) { ElectricalView() })
        case .network: return AnyView(NavigationLink(model.tr("Red")) { NetworkView() })
        default: return nil
        }
    }

    private func mark(_ value: Bool?) {
        let done = value == nil ? model.tr("Marca de falsa alarma quitada") : model.tr("Marcada como falsa alarma")
        Task {
            if await model.order(done, waiting: model.tr("Cambiar la marca de falsa alarma"), { _ in try await model.controller.markFalseAlarm(alarm.id, value: value) }) {
                await model.refresh()
                dismiss()
            }
        }
    }

    /// A label above its value, read by VoiceOver as one phrase.
    private func line(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption).foregroundColor(Theme.muted)
            Text(value)
        }
        .accessibilityElement(children: .combine)
        .listRowBackground(Theme.surface)
    }
}
