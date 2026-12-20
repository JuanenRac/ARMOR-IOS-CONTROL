// ARMOR-IOS-CONTROL - the long-term energy accounting the server keeps (GET /api/v1/energy/subjects and /api/v1/energy/history): what a battery, an inverter or a grid meter took and gave per period,
// with the coverage of readings and where each figure comes from. Read only. A figure nobody reported is missing (never zero) and is written as a dash. The same rules as Studio and the Android app.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>. GPL-3.0-or-later.
import Foundation

/// What has hours in the accounting: `kind` is battery, inverter or grid; `id` is `node/device[/module]` or the node of a grid meter.
public struct EnergySubject: Equatable, Sendable {
    public let kind: String, id: String, name: String
    public init(kind: String, id: String, name: String) { self.kind = kind; self.id = id; self.name = name }
}

/// A period; a figure nobody reported is not in `values`.
public struct EnergyBucket: Equatable, Sendable {
    public let start: String, end: String
    public let coveragePct: Double
    public let partial: Bool
    public let values: [String: Double]
    public init(start: String, end: String, coveragePct: Double, partial: Bool, values: [String: Double]) {
        self.start = start; self.end = end; self.coveragePct = coveragePct; self.partial = partial; self.values = values
    }
}

public struct EnergySeries: Equatable, Sendable {
    public let from: String, to: String
    public let coveragePct: Double
    public let partial: Bool
    public let totals: [String: Double]
    public let buckets: [EnergyBucket]
}

/// The answer of the server: the period asked for, and the one just before it when that was asked.
public struct EnergyAnswer: Equatable, Sendable {
    public let kind: String, subject: String, step: String
    public let basis: [String: String]
    public let extras: [String: Double]
    public let series: EnergySeries
    public let previous: EnergySeries?
}

public struct EnergyQuery: Equatable, Sendable, Hashable {
    public let kind: String, subject: String, step: String
    public let fromMs: Int, toMs: Int
    public let compare: Bool
    public init(kind: String, subject: String, step: String, fromMs: Int, toMs: Int, compare: Bool) {
        self.kind = kind; self.subject = subject; self.step = step; self.fromMs = fromMs; self.toMs = toMs; self.compare = compare
    }
}

/// What the screen draws of a bar: the rectangles above and below the line of zero, in a drawing of the size asked.
public struct EnergySegment: Equatable, Sendable {
    public let key: String
    public let color: UInt32
    public let value: Double
    public let y: Double, height: Double
}
public struct EnergyBar: Equatable, Sendable {
    public let bucket: EnergyBucket
    public let x: Double, width: Double
    public let segments: [EnergySegment]
}
public struct EnergyLayout: Equatable, Sendable {
    public let zero: Double
    public let max: Double
    public let bars: [EnergyBar]
}

public enum EnergyParser {
    public static let kinds = ["battery", "inverter", "grid"]

    private static func values(_ o: JSON?) -> [String: Double] {
        var out: [String: Double] = [:]
        for (key, value) in o ?? [:] {
            if let number = (value as? Double) ?? (value as? Int).map(Double.init), number.isFinite { out[key] = number }
        }
        return out
    }

    private static func series(_ o: JSON?) -> EnergySeries? {
        guard let o, o["buckets"] is [Any] else { return nil }
        let buckets: [EnergyBucket] = o.objects("buckets").compactMap { b in
            let start = b.str("start")
            return start.isEmpty ? nil : EnergyBucket(start: start, end: b.str("end"), coveragePct: b.double("coverage_pct") ?? 0, partial: b.bool("partial"), values: values(b.object("values")))
        }
        return EnergySeries(from: o.str("from"), to: o.str("to"), coveragePct: o.double("coverage_pct") ?? 0, partial: o.bool("partial"), totals: values(o.object("totals")), buckets: buckets)
    }

    /// The subjects of the accounting, in the order the server gives them; one without a kind or an id is left out.
    public static func subjects(_ root: JSON) -> [EnergySubject] {
        root.objects("subjects").compactMap { s in
            let kind = s.str("kind"), id = s.str("id")
            return kinds.contains(kind) && !id.isEmpty ? EnergySubject(kind: kind, id: id, name: s.str("name")) : nil
        }
    }

    /// The answer, or nil when it has no list of periods (a server that answers something else).
    public static func answer(_ root: JSON) -> EnergyAnswer? {
        let kind = root.str("kind")
        guard kinds.contains(kind), let now = series(root) else { return nil }
        var basis: [String: String] = [:]
        for (key, value) in root.object("basis") ?? [:] { if let text = value as? String { basis[key] = text } }
        return EnergyAnswer(kind: kind, subject: root.str("subject"), step: root.str("step"), basis: basis, extras: values(root.object("extras")), series: now, previous: series(root.object("previous")))
    }
}

public enum EnergyMath {
    public static let hour = 3_600_000, day = 24 * 3_600_000
    public static let steps = ["1h", "6h", "24h", "7d", "month"]
    private static let stepMs: [String: Int] = ["1h": hour, "6h": 6 * hour, "24h": day, "7d": 7 * day, "month": 30 * day]

    /// The ranges that can be asked for, each with the step that suits it.
    public struct EnergyRange: Equatable, Sendable { public let id: String, ms: Int, step: String }
    public static let ranges = [EnergyRange(id: "1h", ms: hour, step: "1h"), EnergyRange(id: "6h", ms: 6 * hour, step: "1h"), EnergyRange(id: "24h", ms: day, step: "1h"),
                                EnergyRange(id: "7d", ms: 7 * day, step: "24h"), EnergyRange(id: "30d", ms: 30 * day, step: "24h"), EnergyRange(id: "1y", ms: 365 * day, step: "month")]

    /// The steps that give a range no more than the 2000 periods the server answers (and, for a short one, something to see).
    public static func stepsFor(_ range: EnergyRange) -> [String] {
        steps.filter { step in
            let length = stepMs[step] ?? day
            return Double(range.ms) / Double(length) <= 1900 && (length <= range.ms || step == "1h")
        }
    }

    /// The figures of each kind, with their unit, in the order they are shown.
    public static let fields: [String: [(key: String, unit: String)]] = [
        "battery": [("charge_wh", "Wh"), ("discharge_wh", "Wh"), ("charge_ah", "Ah"), ("discharge_ah", "Ah"), ("charge_s", "s"), ("discharge_s", "s"), ("idle_s", "s"), ("soc_first", "%"), ("soc_last", "%"),
                    ("voltage_min", "V"), ("voltage_max", "V"), ("current_min", "A"), ("current_max", "A"), ("temp_min", "C"), ("temp_max", "C"), ("delta_mv_min", "mV"), ("delta_mv_max", "mV")],
        "inverter": [("pv_wh", "Wh"), ("load_wh", "Wh"), ("battery_charge_wh", "Wh"), ("battery_discharge_wh", "Wh"), ("grid_import_est_wh", "Wh"), ("pv_counter_wh", "Wh"), ("load_counter_wh", "Wh"),
                     ("pv_counter_gap_wh", "Wh"), ("load_counter_gap_wh", "Wh"), ("grid_present_s", "s")],
        "grid": [("import_wh", "Wh"), ("export_wh", "Wh"), ("estimated_s", "s")],
    ]
    public static let extras: [(key: String, unit: String)] = [("round_trip_pct", "%"), ("equivalent_cycles", "n"), ("self_sufficiency_pct", "%")]

    /// What is stacked above the line (what came out of the subject) and below it (what went into it), with their colours.
    public static let bars: [String: (up: [(key: String, color: UInt32)], down: [(key: String, color: UInt32)])] = [
        "battery": (up: [("discharge_wh", 0xFFFFB020)], down: [("charge_wh", 0xFF5DF0C4)]),
        "inverter": (up: [("pv_wh", 0xFFFFB020), ("grid_import_est_wh", 0xFF9B8CFF), ("battery_discharge_wh", 0xFF5DF0C4)], down: [("load_wh", 0xFF00E5FF), ("battery_charge_wh", 0xFF2F9E83)]),
        "grid": (up: [("import_wh", 0xFF9B8CFF)], down: [("export_wh", 0xFFFFB020)]),
    ]

    /// A figure as a person reads it; a missing one is a dash.
    public static func format(_ value: Double?, _ unit: String) -> String {
        guard let value, value.isFinite else { return "\u{2013}" }
        switch unit {
        case "Wh": return abs(value) >= 1000 ? String(format: abs(value) >= 100_000 ? "%.0f kWh" : "%.2f kWh", value / 1000) : String(format: "%.0f Wh", value)
        case "s": let minutes = Int(((value / 60).rounded())); return String(format: "%d h %02d min", minutes / 60, minutes % 60)
        case "C": return String(format: "%.1f \u{00B0}C", value)
        case "n": return String(format: "%.2f", value)
        case "%": return String(format: "%.1f %%", value)
        case "V": return String(format: "%.2f V", value)
        case "mV": return String(format: "%.0f mV", value)
        default: return String(format: "%.1f ", value) + unit
        }
    }

    /// The change against the period before, in percent; nil when either is missing or there was nothing before.
    public static func changePct(_ now: Double?, _ before: Double?) -> Int? {
        guard let now, let before, before != 0 else { return nil }
        return Int(((now - before) / abs(before) * 100).rounded())
    }

    /// The rectangles of the bars in a drawing of `width` by `height`: what a subject gave above the line, what it took below it. A figure that is missing or not above zero is not drawn.
    public static func layout(kind: String, buckets: [EnergyBucket], width: Double, height: Double) -> EnergyLayout {
        guard let sides = bars[kind] else { return EnergyLayout(zero: height / 2, max: 0, bars: []) }
        func sum(_ b: EnergyBucket, _ list: [(key: String, color: UInt32)]) -> Double { list.reduce(0) { $0 + Swift.max(0, b.values[$1.key] ?? 0) } }
        let top = Swift.max(0, buckets.map { sum($0, sides.up) }.max() ?? 0)
        let bottom = Swift.max(0, buckets.map { sum($0, sides.down) }.max() ?? 0)
        let span = top + bottom
        let scale = span > 0 ? height / span : 0
        let zero = span > 0 ? top * scale : height / 2
        let slot = width / Double(Swift.max(1, buckets.count))
        let made: [EnergyBar] = buckets.enumerated().map { index, bucket in
            var segments: [EnergySegment] = []
            var above = zero, below = zero
            for (key, color) in sides.up { let v = Swift.max(0, bucket.values[key] ?? 0); if v > 0 { above -= v * scale; segments.append(EnergySegment(key: key, color: color, value: v, y: above, height: v * scale)) } }
            for (key, color) in sides.down { let v = Swift.max(0, bucket.values[key] ?? 0); if v > 0 { segments.append(EnergySegment(key: key, color: color, value: v, y: below, height: v * scale)); below += v * scale } }
            return EnergyBar(bucket: bucket, x: Double(index) * slot + slot * 0.1, width: Swift.max(1, slot * 0.8), segments: segments)
        }
        return EnergyLayout(zero: zero, max: Swift.max(top, bottom), bars: made)
    }

    /// The choices of the selector: for each kind that has subjects, its total, then the battery groups or inverters of the declared installation with what nobody owns (the server asks for them
    /// as `@id` and `@unassigned`), then every source. The value is `kind:subject`. The same rules as Studio.
    public static func choices(_ subjects: [EnergySubject], topology: EnergyTopologyView? = nil) -> [(value: String, kind: String, subject: String)] {
        EnergyParser.kinds.flatMap { kind -> [(value: String, kind: String, subject: String)] in
            let own = subjects.filter { $0.kind == kind }
            if own.isEmpty { return [] }
            var places: [String] = []
            if kind == "battery" { places = topology?.groups.map(\.id) ?? [] }
            if kind == "inverter" { places = topology?.inverters.map(\.id) ?? [] }
            if !places.isEmpty { places.append("unassigned") }
            let declared = places.map { (value: "\(kind):@\($0)", kind: kind, subject: "@\($0)") }
            return [(value: "\(kind):total", kind: kind, subject: "total")] + declared + own.map { (value: "\(kind):\($0.id)", kind: kind, subject: $0.id) }
        }
    }

    /// What a choice is called: a total, what nobody owns, a declared group or inverter by its name, or a source by its name (its id when it has none).
    public static func choiceLabel(kind: String, subject: String, subjects: [EnergySubject], topology: EnergyTopologyView?, _ t: Translator) -> String {
        if subject == "total" { return totalLabel(kind, t) }
        if subject == "@unassigned" { return kind == "battery" ? t.tr("Baterías sin asignar") : t.tr("Inversores sin asignar") }
        if subject.hasPrefix("@") {
            let id = String(subject.dropFirst())
            return kind == "battery" ? t.trf("Grupo: %s", topology?.groupName(id) ?? id) : t.trf("Inversor: %s", topology?.inverterName(id) ?? id)
        }
        let name = subjects.first { $0.kind == kind && $0.id == subject }?.name ?? ""
        return name.isEmpty ? subject : name
    }

    /// The name of a period: the day and hour for the short steps, the day for the long ones.
    public static func periodLabel(_ start: String, step: String) -> String {
        let reader = ISO8601DateFormatter()
        reader.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let plain = ISO8601DateFormatter()
        guard let date = reader.date(from: start) ?? plain.date(from: start) else { return start }
        let writer = DateFormatter()
        writer.dateFormat = step == "1h" || step == "6h" ? "dd/MM HH:mm" : step == "month" ? "MM/yyyy" : "dd/MM"
        return writer.string(from: date)
    }

    public static func fieldLabel(_ key: String, _ t: Translator) -> String {
        switch key {
        case "charge_wh": return t.tr("Energía cargada")
        case "discharge_wh": return t.tr("Energía descargada")
        case "charge_ah": return t.tr("Carga recibida")
        case "discharge_ah": return t.tr("Carga entregada")
        case "charge_s": return t.tr("Tiempo cargando")
        case "discharge_s": return t.tr("Tiempo descargando")
        case "idle_s": return t.tr("Tiempo en reposo")
        case "soc_first": return t.tr("Estado de carga al inicio")
        case "soc_last": return t.tr("Estado de carga al final")
        case "voltage_min": return t.tr("Tensión mínima")
        case "voltage_max": return t.tr("Tensión máxima")
        case "current_min": return t.tr("Corriente mínima")
        case "current_max": return t.tr("Corriente máxima")
        case "temp_min": return t.tr("Temperatura mínima")
        case "temp_max": return t.tr("Temperatura máxima")
        case "delta_mv_min": return t.tr("Menor desequilibrio de celdas")
        case "delta_mv_max": return t.tr("Mayor desequilibrio de celdas")
        case "pv_wh": return t.tr("De los paneles")
        case "load_wh": return t.tr("A la casa")
        case "battery_charge_wh": return t.tr("A la batería")
        case "battery_discharge_wh": return t.tr("De la batería")
        case "grid_import_est_wh": return t.tr("De la red")
        case "pv_counter_wh": return t.tr("Paneles, según el contador")
        case "load_counter_wh": return t.tr("Casa, según el contador")
        case "pv_counter_gap_wh": return t.tr("Paneles, contado durante un silencio")
        case "load_counter_gap_wh": return t.tr("Casa, contado durante un silencio")
        case "grid_present_s": return t.tr("Tiempo con red presente")
        case "import_wh": return t.tr("Comprado a la red")
        case "export_wh": return t.tr("Vertido a la red")
        case "estimated_s": return t.tr("Tiempo con potencia estimada")
        case "round_trip_pct": return t.tr("Rendimiento de ida y vuelta")
        case "equivalent_cycles": return t.tr("Ciclos completos equivalentes")
        case "self_sufficiency_pct": return t.tr("Cubierto sin la red")
        default: return key
        }
    }

    public static func basisLabel(_ basis: String?, _ t: Translator) -> String? {
        switch basis {
        case "integrated": return t.tr("sumado de las lecturas")
        case "device_counter": return t.tr("contador del propio equipo")
        case "estimated": return t.tr("estimado")
        default: return nil
        }
    }

    public static func rangeLabel(_ id: String, _ t: Translator) -> String {
        switch id {
        case "1h": return t.tr("Última hora")
        case "6h": return t.tr("Últimas 6 horas")
        case "24h": return t.tr("Últimas 24 horas")
        case "7d": return t.tr("Últimos 7 días")
        case "30d": return t.tr("Últimos 30 días")
        default: return t.tr("Último año")
        }
    }

    public static func stepLabel(_ id: String, _ t: Translator) -> String {
        switch id {
        case "1h": return t.tr("Por hora")
        case "6h": return t.tr("Cada 6 horas")
        case "24h": return t.tr("Por día")
        case "7d": return t.tr("Por semana")
        default: return t.tr("Por mes")
        }
    }

    public static func totalLabel(_ kind: String, _ t: Translator) -> String {
        switch kind {
        case "battery": return t.tr("Todos los packs de baterías")
        case "inverter": return t.tr("Todos los inversores")
        default: return t.tr("Todos los contadores de red")
        }
    }
}
