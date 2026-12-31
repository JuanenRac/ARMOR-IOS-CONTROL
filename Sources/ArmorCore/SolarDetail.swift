// ARMOR-IOS-CONTROL - everything else an inverter or a battery stack tells (settings, factory values, options, the battery as the inverter hears it, the BMS switches), as titled rows.
// Only what the equipment said becomes a row: nothing is filled in. Read only. The same rows as the Android app.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>. GPL-3.0-or-later.
import Foundation

/// A piece of a value: a phrase of the app (written in Spanish, to be translated), a literal of the equipment, or both.
public struct DetailPart: Equatable, Sendable {
    public let phrase: String?
    public let text: String
    public init(phrase: String? = nil, text: String = "") { self.phrase = phrase; self.text = text }
    public func words(_ t: Translator) -> String { [phrase.map { t.tr($0) } ?? "", text].filter { !$0.isEmpty }.joined(separator: " ") }
}

public struct DetailRow: Equatable, Sendable {
    /// The label as a Spanish phrase; `number` fills its hole when it has one.
    public let label: String
    public let number: Int?
    public let parts: [DetailPart]
    public let separator: String
    public let warn: Bool
    public init(_ label: String, _ parts: [DetailPart], number: Int? = nil, separator: String = " · ", warn: Bool = false) {
        self.label = label; self.parts = parts; self.number = number; self.separator = separator; self.warn = warn
    }
    public func title(_ t: Translator) -> String { number.map { t.trf(label, $0) } ?? t.tr(label) }
    public func value(_ t: Translator) -> String { parts.map { $0.words(t) }.joined(separator: separator) }
}

public struct DetailSection: Equatable, Sendable {
    public let title: String
    public let rows: [DetailRow]
}

public enum SolarDetail {
    /// Marks a Spanish phrase for the language tables; the view translates it when it shows it.
    private static func tr(_ es: String) -> String { es }

    private static func plain(_ value: Double) -> String {
        String(format: value == value.rounded() ? "%.0f" : "%.1f", locale: Locale(identifier: "en_US_POSIX"), value)
    }
    private static func amount(_ json: JSON, _ key: String, _ unit: String) -> String? { json.double(key).map { plain($0) + " " + unit } }
    private static func said(_ json: JSON, _ key: String) -> String? {
        let text = json.str(key)
        return text.isEmpty ? nil : text
    }
    private static func words(_ json: JSON, _ key: String) -> [String] { (json[key] as? [Any] ?? []).compactMap { $0 as? String }.filter { !$0.isEmpty } }
    private static func numbers(_ json: JSON, _ key: String) -> [Double] { (json[key] as? [Any] ?? []).compactMap { ($0 as? Double) ?? ($0 as? Int).map { Double($0) } } }

    private static func row(_ label: String, _ value: String?, warn: Bool = false) -> DetailRow? { value.map { DetailRow(label, [DetailPart(text: $0)], warn: warn) } }
    private static func joined(_ label: String, _ values: [String?]) -> DetailRow? {
        let parts = values.compactMap { $0 }.map { DetailPart(text: $0) }
        return parts.isEmpty ? nil : DetailRow(label, parts)
    }
    private static func section(_ title: String, _ rows: [DetailRow?]) -> DetailSection? {
        let present = rows.compactMap { $0 }
        return present.isEmpty ? nil : DetailSection(title: title, rows: present)
    }

    private static let choices: [String: String] = [
        "flooded": tr("Abierta (inundada)"), "user": tr("Definida por el usuario"), "appliance": tr("Electrodomésticos (ancho)"), "ups": tr("SAI (estrecho)"), "utility_first": tr("Primero la red"),
        "solar_first": tr("Primero el sol"), "sbu": tr("Sol, luego batería, luego red"), "solar_and_utility": tr("Sol y red"), "solar_only": tr("Solo el sol"),
    ]
    private static let options: [String: String] = [
        "buzzer": tr("Zumbador"), "overload_bypass": tr("Bypass en sobrecarga"), "feed_to_grid": tr("Vertido a la red"), "power_saving": tr("Ahorro de energía"),
        "lcd_return_default": tr("La pantalla vuelve a la primera página"), "overload_restart": tr("Reinicio tras sobrecarga"), "temperature_restart": tr("Reinicio tras sobrecalentamiento"),
        "lcd_backlight": tr("Luz de la pantalla"), "source_interrupt_alarm": tr("Aviso al fallar la fuente principal"), "fault_record": tr("Registro de fallos"),
    ]
    /// The wording of a source priority, as a phrase to translate; nil for a value without one.
    public static func priorityPhrase(_ value: String) -> String? { choices[value] }

    private static func choice(_ label: String, _ json: JSON, _ key: String) -> DetailRow? {
        said(json, key).map { value in DetailRow(label, [choices[value].map { DetailPart(phrase: $0) } ?? DetailPart(text: value == "agm" ? "AGM" : value)]) }
    }

    private static func ratings(_ r: JSON?) -> [DetailRow?] {
        guard let r else { return [] }
        let figures: [(String, String, String)] = [
            (tr("Salida nominal (aparente)"), "out_rating_va", "VA"), (tr("Salida nominal (activa)"), "out_rating_w", "W"), (tr("Tensión de salida nominal"), "out_rating_v", "V"),
            (tr("Frecuencia de salida nominal"), "out_rating_hz", "Hz"), (tr("Tensión nominal de la red"), "grid_rating_v", "V"), (tr("Tensión de la batería"), "battery_rating_v", "V"),
            (tr("Tensión de carga de absorción"), "battery_bulk_v", "V"), (tr("Tensión de carga de flotación"), "battery_float_v", "V"), (tr("Corte por batería baja"), "battery_under_v", "V"),
            (tr("Recargar desde la red por debajo de"), "battery_recharge_v", "V"), (tr("Corriente máxima de carga"), "max_charge_a", "A"), (tr("Corriente máxima de carga desde la red"), "max_ac_charge_a", "A"),
        ]
        var rows: [DetailRow?] = figures.map { row($0.0, amount(r, $0.1, $0.2)) }
        rows.append(choice(tr("Tipo de batería"), r, "battery_type"))
        rows.append(choice(tr("Rango de tensión de entrada"), r, "input_range"))
        rows.append(choice(tr("Prioridad de la fuente de salida"), r, "output_priority"))
        rows.append(choice(tr("Prioridad de la fuente de carga"), r, "charger_priority"))
        return rows
    }

    private static func optionRow(_ label: String, _ r: JSON, _ key: String) -> DetailRow? {
        let parts = words(r, key).map { name in options[name].map { DetailPart(phrase: $0) } ?? DetailPart(text: name.replacingOccurrences(of: "_", with: " ")) }
        return parts.isEmpty ? nil : DetailRow(label, parts, separator: ", ")
    }

    private static func currents(_ label: String, _ r: JSON, _ key: String) -> DetailRow? {
        let list = numbers(r, key)
        return list.isEmpty ? nil : row(label, list.map(plain).joined(separator: ", ") + " A")
    }

    private static func unitRow(_ u: JSON) -> DetailRow? {
        let named: [(String, String, String)] = [(tr("Red"), "grid_v", "V"), (tr("Salida"), "out_v", "V")]
        var parts = named.compactMap { entry in amount(u, entry.1, entry.2).map { DetailPart(phrase: entry.0, text: $0) } }
        if let va = amount(u, "out_va", "VA") { parts.append(DetailPart(text: va)) }
        if let percent = amount(u, "battery_percent", "%") { parts.append(DetailPart(phrase: tr("Batería"), text: percent)) }
        if let panels = amount(u, "pv_v", "V") { parts.append(DetailPart(phrase: tr("Paneles"), text: panels)) }
        if let charging = amount(u, "charging_a", "A") { parts.append(DetailPart(text: charging)) }
        if let serial = said(u, "serial") { parts.append(DetailPart(text: serial)) }
        return parts.isEmpty ? nil : DetailRow(tr("Unidad %s"), parts, number: u.int("unit") + 1)
    }

    /// The sections of an inverter, from its reading as the server gives it.
    public static func inverter(_ r: JSON) -> [DetailSection] {
        let clamped = words(r, "clamped").map { $0.replacingOccurrences(of: "_", with: " ") }.joined(separator: ", ")
        var unitRows: [DetailRow?] = [
            row(tr("Número de serie"), said(r, "serial")),
            row(tr("Firmware"), said(r, "firmware")),
            joined(tr("Salida"), [amount(r, "out_v", "V"), amount(r, "out_hz", "Hz"), amount(r, "out_va", "VA")]),
            joined(tr("Corriente de los paneles"), [amount(r, "pv_a", "A"), amount(r, "pv2_a", "A"), amount(r, "pv3_a", "A")]),
            row(tr("Bus de continua"), amount(r, "bus_v", "V")),
            row(tr("Potencia aparente del sistema"), amount(r, "total_out_va", "VA")),
            row(tr("Carga del sistema"), amount(r, "total_load_percent", "%")),
            row(tr("Corriente de carga del sistema"), amount(r, "total_charging_a", "A")),
        ]
        if r.has("warnings_known") && !r.bool("warnings_known") { unitRows.append(DetailRow(tr("Avisos"), [DetailPart(phrase: tr("desconocidos"))])) }
        unitRows.append(row(tr("Cifras recortadas por imposibles"), clamped.isEmpty ? nil : clamped, warn: true))

        var settings = ratings(r.object("ratings"))
        settings.append(optionRow(tr("Opciones activadas"), r, "options_on"))
        settings.append(optionRow(tr("Opciones desactivadas"), r, "options_off"))
        settings.append(currents(tr("Corrientes de carga que admite el equipo"), r, "charge_current_options_a"))
        settings.append(currents(tr("Corrientes de carga desde la red que admite"), r, "ac_charge_current_options_a"))

        var heard: DetailSection?
        if let bms = r.object("bms") {
            var rows: [DetailRow?] = []
            if !bms.bool("connected") {
                rows = [DetailRow(tr("Estado"), [DetailPart(phrase: tr("El inversor no oye ninguna batería en su línea de batería."))])]
            } else {
                let asks: (String, String) -> DetailRow? = { label, key in bms.has(key) ? DetailRow(label, [DetailPart(phrase: bms.bool(key) ? tr("Sí") : tr("No"))]) : nil }
                rows = [row(tr("Carga"), amount(bms, "soc_percent", "%")),
                        asks(tr("Pide carga forzada"), "force_charge"), asks(tr("Pide parar la carga"), "stop_charge"), asks(tr("Pide parar la descarga"), "stop_discharge"),
                        row(tr("Tensión de carga recomendada"), amount(bms, "bulk_v", "V")), row(tr("Tensión de carga de flotación"), amount(bms, "float_v", "V")),
                        row(tr("Tensión de corte en descarga"), amount(bms, "cutoff_v", "V")), row(tr("Límite de corriente de carga"), amount(bms, "max_charge_a", "A")),
                        row(tr("Límite de corriente de descarga"), amount(bms, "max_discharge_a", "A"))]
            }
            heard = section(tr("La batería según la oye el inversor"), rows)
        }
        return [section(tr("Datos del equipo"), unitRows), section(tr("Sistema en paralelo"), r.objects("units").map(unitRow)), section(tr("Ajustes del equipo"), settings),
                section(tr("Ajustes de fábrica del equipo"), ratings(r.object("defaults"))), heard].compactMap { $0 }
    }

    /// What a battery stack says beyond its figures: the switches of its BMS and what the first battery counts of the whole stack.
    public static func battery(_ r: JSON) -> [DetailRow] {
        let mos = r.double("charge_mos").map { plain($0) + " / " + (r.double("discharge_mos").map(plain) ?? "–") }
        var rows: [DetailRow?] = []
        if r.bool("protecting") {
            rows.append(DetailRow(tr("Una protección ha cortado un MOSFET"), [DetailPart(text: mos ?? "–")], warn: true))
        } else {
            rows.append(row(tr("MOSFET carga / descarga (código de estado)"), mos))
        }
        rows.append(row(tr("Celdas equilibrándose"), r.double("balancing").map(plain)))
        if let system = r.object("bms_system") {
            let total = system.double("modules_total")
            rows.append(row(tr("Módulos presentes"), system.double("modules_present").map { present in plain(present) + (total.map { " / " + plain($0) } ?? "") }))
            rows.append(row(tr("Carga restante"), amount(system, "remaining_ah", "Ah")))
            rows.append(row(tr("Capacidad a plena carga"), amount(system, "full_capacity_ah", "Ah")))
        }
        return rows.compactMap { $0 }
    }

    /// The batteries that stopped answering (the node counts them out and says so), by their number.
    public static func absent(_ r: JSON) -> [Int] { r.objects("stack").filter { !$0.bool("present") && $0.bool("absent") }.map { $0.int("n") } }
}
