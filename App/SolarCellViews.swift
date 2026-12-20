// ARMOR-IOS-CONTROL - the pictures of a battery: its state in words and colour and every cell of every module (the same as the Android app).
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>. GPL-3.0-or-later.
import SwiftUI
import ArmorCore

func levelColor(_ level: CellLevel, stale: Bool = false) -> Color {
    if stale { return Theme.muted }
    switch level {
    case .fault: return Theme.danger
    case .warn: return Theme.amber
    case .ok: return Theme.ok
    }
}

func levelIcon(_ level: CellLevel) -> String {
    switch level {
    case .fault: return "exclamationmark.octagon.fill"
    case .warn: return "exclamationmark.triangle.fill"
    case .ok: return "checkmark.circle.fill"
    }
}

/// A soft pulse (once a second by default) for a fault; steady when there is none or when the person asked the phone to reduce motion.
struct FaultBlink: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let active: Bool
    let periodMs: Int
    @State private var dim = false

    func body(content: Content) -> some View {
        content
            .opacity(active && !reduceMotion && dim ? 0.4 : 1)
            .onAppear {
                guard active && !reduceMotion else { return }
                let half = Double(max(periodMs, SolarViewSettings.fastestBlinkMs)) / 2000
                withAnimation(.easeInOut(duration: half).repeatForever(autoreverses: true)) { dim = true }
            }
    }
}

/// Icon, word and colour together: the state is never told by the colour alone.
struct LevelChip: View {
    @EnvironmentObject var model: AppModel
    let level: CellLevel
    let stale: Bool
    let settings: SolarViewSettings

    var body: some View {
        let color = levelColor(level, stale: stale)
        HStack(spacing: 4) {
            Image(systemName: levelIcon(level)).modifier(FaultBlink(active: level == .fault && !stale, periodMs: settings.blinkPeriodMs))
            Text(word)
        }
        .font(.caption2.weight(.bold)).foregroundColor(color)
        .padding(.horizontal, 8).padding(.vertical, 3)
        .background(color.opacity(0.18), in: Capsule())
        .overlay(Capsule().stroke(color, lineWidth: 1))
        .id(level)
    }

    private var word: String {
        switch level {
        case .fault: return model.tr("Fallo")
        case .warn: return model.tr("Aviso")
        case .ok: return model.tr("Correcto")
        }
    }
}

private struct CellTile: View {
    @EnvironmentObject var model: AppModel
    let cell: CellView
    let stale: Bool
    let settings: SolarViewSettings

    private var color: Color { levelColor(cell.level, stale: stale) }
    private var calm: Bool { cell.level == .ok }

    private var mark: String {
        if cell.highest { return "▲ " + model.tr("máx") }
        if cell.lowest { return "▼ " + model.tr("mín") }
        return ""
    }

    private var spokenLevel: String {
        switch cell.level {
        case .fault: return model.tr("Fallo")
        case .warn: return model.tr("Aviso")
        case .ok: return model.tr("Correcto")
        }
    }

    private var spoken: String {
        let name: String = model.trf("Celda %s", cell.number)
        let volts: String = SolarText.cell(cell.volts) + " V"
        let extra: String = mark.isEmpty ? "" : ", \(mark)"
        let balancing: String = cell.balancing ? ", " + model.tr("equilibrando") : ""
        return "\(name): \(volts), \(spokenLevel)\(extra)\(balancing)"
    }

    private var header: some View {
        HStack(spacing: 3) {
            Text(String(cell.number)).font(.caption2).foregroundColor(Theme.muted)
            if cell.balancing { Text("\u{2696}").font(.caption2).foregroundColor(Theme.accent) }
            if !calm { Image(systemName: levelIcon(cell.level)).font(.caption2).foregroundColor(color) }
            Spacer(minLength: 0)
            Text(mark).font(.caption2).foregroundColor(cell.highest ? Theme.accent : Theme.amber)
        }
    }

    private var bar: some View {
        GeometryReader { space in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.muted.opacity(0.25))
                Capsule().fill(color).frame(width: space.size.width * CGFloat(cell.fill))
            }
        }.frame(height: 5)
    }

    private var border: some View {
        RoundedRectangle(cornerRadius: 10)
            .stroke(cell.balancing ? Theme.accent : color.opacity(calm ? 0.35 : 1), style: StrokeStyle(lineWidth: cell.balancing ? 1.5 : (calm ? 1 : 2), dash: cell.balancing ? [6, 4] : []))
            .modifier(FaultBlink(active: cell.level == .fault && !stale, periodMs: settings.blinkPeriodMs))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            header
            Text(SolarText.cell(cell.volts) + " V").font(.system(.footnote, design: .monospaced)).foregroundColor(.white)
                .lineLimit(1).minimumScaleFactor(0.6)
            bar
        }
        .padding(6)
        .background(color.opacity(calm ? 0.10 : 0.22), in: RoundedRectangle(cornerRadius: 10))
        .overlay(border)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }
}

/// One module of a stack: its state, its numbers, what is wrong, every cell, and on request what it says about itself.
struct ModuleSection: View {
    @EnvironmentObject var model: AppModel
    @ScaledMetric(relativeTo: .footnote) private var scale: CGFloat = 1
    @State private var details = false
    let device: SolarDevice
    let view: ModuleView
    let settings: SolarViewSettings
    var silenced: Bool = false

    var body: some View {
        let module = view.module
        let color = levelColor(view.level, stale: device.stale)
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(model.trf("Módulo %s", module.number)).font(.subheadline.weight(.semibold))
                Spacer()
                LevelChip(level: view.level, stale: device.stale, settings: settings)
            }
            if silenced { Text(model.tr("Batería silenciada")).font(.caption2).foregroundColor(Theme.amber) }
            Text(summary).font(.caption).foregroundColor(Theme.muted)
            if let soc = module.socPercent { ProgressView(value: Double(min(100, max(0, soc))), total: 100).tint(device.stale ? Theme.muted : socColor(soc)) }
            ForEach(troubleLines, id: \.self) { line in
                Label(line, systemImage: levelIcon(view.level)).font(.caption2).foregroundColor(color)
            }
            if view.cells.isEmpty {
                Text(model.tr("Sin lectura de celdas")).font(.caption2).foregroundColor(Theme.muted)
            } else {
                // As many tiles to a row as fit without cutting a voltage; larger text, wider tiles.
                LazyVGrid(columns: [GridItem(.adaptive(minimum: CGFloat(settings.minCellTileDp) * max(1, scale)), spacing: 6)], spacing: 6) {
                    ForEach(view.cells) { cell in CellTile(cell: cell, stale: device.stale, settings: settings) }
                }
            }
            if !module.sensors.isEmpty {
                // every sensor with what it measures: the board, each group of cells, the transistors
                Text(module.sensors.map { SolarText.sensorName($0, model.translator) + " " + SolarText.celsius($0.celsius) + (!$0.state.isEmpty && $0.state != "Normal" ? " (" + $0.state + ")" : "") }.joined(separator: " · "))
                    .font(.caption2).foregroundColor(Theme.muted)
                if let low = module.temperatureLowC, let high = module.temperatureHighC {
                    Text(model.tr("Mín. / máx. de las celdas") + ": " + SolarText.celsius(low) + " / " + SolarText.celsius(high)).font(.caption2).foregroundColor(Theme.muted)
                }
            } else if !module.temperaturesC.isEmpty {
                Text(model.tr("Sensores: ") + module.temperaturesC.map { SolarText.celsius($0) }.joined(separator: " · ")).font(.caption2).foregroundColor(Theme.muted)
            }
            if let today = device.dayCells?.modules.first(where: { $0.number == module.number }) {
                Text(todayLine(today)).font(.caption2).foregroundColor(Theme.muted)
            }
            Button(details ? model.tr("Ocultar detalles") : model.tr("Ver detalles")) { details.toggle() }
                .buttonStyle(.borderless).font(.caption)
            if details { detailLines(module) }
        }
        .padding(10)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(color.opacity(0.45), lineWidth: 1))
    }

    private var summary: String {
        let module = view.module
        let state: String
        switch module.state {
        case "Charge": state = model.tr("Cargando")
        case "Dischg": state = model.tr("Descargando")
        case "Idle": state = model.tr("En reposo")
        default: state = module.state
        }
        var parts: [String] = []
        if let soc = module.socPercent { parts.append(SolarText.percent(soc)) }
        if let volts = module.voltageV { parts.append(SolarText.volts(volts, 2)) }
        if let amps = module.currentA { parts.append(SolarText.amps(amps, 2)) }
        if let temperature = module.temperatureC { parts.append(SolarText.celsius(temperature)) }
        parts.append(state)
        if let spread = view.spreadMv { parts.append("Δ \(spread) mV") }
        return parts.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private var troubleLines: [String] {
        let t = view.trouble
        var lines: [String] = []
        if !t.state.isEmpty { lines.append(model.trf("El módulo informa el estado %s", t.state)) }
        if !t.leftOut.isEmpty { lines.append(model.trf("Cifra imposible descartada: %s", t.leftOut.joined(separator: ", "))) }
        if t.bmsError { lines.append(model.tr("Fallo del BMS") + ": SysError") }
        if !t.unreadCells.isEmpty { lines.append(model.trf("Fallo del BMS: celdas sin lectura (0 V): %s", t.unreadCells.map(String.init).joined(separator: ", "))) }
        let said: (ArmorCore.BatteryState) -> String = { state in (state.cell.map { model.tr("celda") + " " + String($0 + 1) + " · " } ?? "") + state.column + " " + state.word }
        if !t.protections.isEmpty { lines.append(model.tr("Protección o alarma") + ": " + t.protections.map(said).joined(separator: "; ")) }
        if !t.notices.isEmpty { lines.append(model.tr("Aviso de la batería") + ": " + t.notices.map(said).joined(separator: "; ")) }
        if !t.abnormalCells.isEmpty { lines.append(model.tr("Celda anormal") + ": " + t.abnormalCells.map(String.init).joined(separator: ", ")) }
        if !t.outOfRangeCells.isEmpty { lines.append(model.trf("Tensión fuera de rango en las celdas %s", t.outOfRangeCells.map(String.init).joined(separator: ", "))) }
        if let spread = t.spreadMv { lines.append(model.trf("Diferencia alta entre celdas: %s mV", spread)) }
        if t.hot { lines.append(model.tr("Temperatura alta")) }
        if t.cold { lines.append(model.tr("Demasiado frío para cargar")) }
        if t.missingCells > 0 { lines.append(model.trf("Leídas %s de %s celdas", view.cells.count, view.cells.count + t.missingCells)) }
        if t.noSheet { lines.append(model.tr("Esta batería no responde a su ficha (modelo, capacidad nominal, historial). Sus celdas y su carga sí se leen; el nodo vuelve a pedirla cada pocos minutos.")) }
        return lines
    }

    private func todayLine(_ today: ModuleDayCells) -> String {
        let word = model.tr("celda")
        let low = SolarText.reach(volts: today.minV, cell: today.minCell, atMs: today.minAt, cellWord: word)
        let high = SolarText.reach(volts: today.maxV, cell: today.maxCell, atMs: today.maxAt, cellWord: word)
        let gap = String(Int((today.deltaV * 1000).rounded()))
        return model.tr("Celdas hoy") + ": " + low + " – " + high + " · Δ " + gap + " mV"
    }

    private func allowedCurrent(_ module: SolarModule) -> String {
        let charge: String = module.maxChargeA.map { String(Int($0.rounded())) } ?? "–"
        let discharge: String = module.maxDischargeA.map { String(Int($0.rounded())) } ?? "–"
        return charge + " / " + discharge + " A"
    }

    @ViewBuilder private func identityLines(_ module: SolarModule) -> some View {
        if !module.serial.isEmpty { ValueLine(label: model.tr("Número de serie"), value: module.serial) }
        // the chip by its name, not the word of the message
        if module.chip == "newer" { ValueLine(label: model.tr("Chip"), value: model.tr("N32G455VEL7 (serie E2/C3)")) }
        if module.chip == "older" { ValueLine(label: model.tr("Chip"), value: "STM32F107") }
        if module.chip == "tm4c123" { ValueLine(label: model.tr("Chip"), value: "TM4C123BH6PZI7") }
        if module.chip == "unknown" { ValueLine(label: model.tr("Chip"), value: model.tr("No se puede saber")) }
        if !module.board.isEmpty { ValueLine(label: model.tr("Placa (Board)"), value: module.board) }
        if let hardware = module.hardware { ValueLine(label: model.tr("Hardware (deducido del número de serie)"), value: SolarText.hardware(hardware, model.translator)) }
        if !module.specification.isEmpty { ValueLine(label: model.tr("Especificación"), value: module.specification) }
        if !module.bootVersion.isEmpty { ValueLine(label: model.tr("Versión de arranque"), value: module.bootVersion) }
        if !module.commVersion.isEmpty { ValueLine(label: model.tr("Versión de comunicación"), value: module.commVersion) }
        if !module.releaseDate.isEmpty { ValueLine(label: model.tr("Fecha del firmware"), value: module.releaseDate) }
    }

    @ViewBuilder private func detailLines(_ module: SolarModule) -> some View {
        if !module.model.isEmpty { ValueLine(label: model.tr("Modelo"), value: module.model) }
        if !module.manufacturer.isEmpty { ValueLine(label: model.tr("Fabricante"), value: module.manufacturer + (module.manufacturerDeduced ? " (" + model.tr("deducido") + ")" : module.manufacturerConfigured ? " (" + model.tr("puesto en el nodo") + ")" : "")) }
        if let port = module.consolePort { ValueLine(label: model.tr("Puerto de consola del nodo"), value: String(port)) }
        if !module.manufactureDate.isEmpty { ValueLine(label: model.tr("Fecha de fabricación"), value: module.manufactureDate) }
        if !module.batteryTime.isEmpty { ValueLine(label: model.tr("Reloj de la batería"), value: module.batteryTime) }
        identityLines(module)
        let versions = [module.boardVersion, module.mainSoftVersion, module.softVersion].filter { !$0.isEmpty }
        if !versions.isEmpty { ValueLine(label: model.tr("Firmware"), value: versions.joined(separator: " · ")) }
        if let cells = module.cellCount { ValueLine(label: model.tr("Celdas"), value: String(cells)) }
        if module.maxChargeA != nil || module.maxDischargeA != nil {
            ValueLine(label: model.tr("Corriente admitida (carga / descarga)"), value: allowedCurrent(module))
        }
        if let baud = module.consoleBaud { ValueLine(label: model.tr("Velocidad de la consola"), value: String(baud)) }
        if !module.sohCounts.isEmpty {
            let weak = SolarText.abnormalCells(module)
            let counts = module.sohCounts.enumerated().map { "\($0.offset + 1):\($0.element)" }.joined(separator: " · ")
            Text(model.tr("Estado de salud de las celdas") + ": " + counts).font(.caption2).foregroundColor(weak.isEmpty ? Theme.muted : Theme.amber)
            Text(model.tr("El recuento de cada celda tal como lo informa la consola de la batería; Abnormal es la palabra de la propia consola para la celda débil. Solo lectura.")).font(.caption2).foregroundColor(Theme.muted)
        }
        let raised = SolarText.raisedCounters(module.counters)
        if !raised.isEmpty {
            Text(model.tr("Contadores de protección") + ": " + raised).font(.caption2).foregroundColor(Theme.amber)
            Text(model.tr("Nombres de la consola de la batería; su significado no es oficial.")).font(.caption2).foregroundColor(Theme.muted)
        }
    }
}
