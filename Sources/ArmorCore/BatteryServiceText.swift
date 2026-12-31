// ARMOR-IOS-CONTROL - the wording of the battery service mode (the source phrases are Spanish; the translator gives them in the language chosen), the same phrases as the Android app, so the eight
// language tables hold one set. Written without a Mac: not built or run yet.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>. GPL-3.0-or-later.
import Foundation

public enum BatteryServiceText {
    public static func caseName(_ caseName: String, _ t: Translator) -> String {
        switch caseName {
        case "short": return t.tr("Corto: la misma batería vuelve")
        case "long": return t.tr("Largo: queda retirada")
        case "swap": return t.tr("Cambio: otra en su lugar")
        case "move_out": return t.tr("Mover: sale de este grupo")
        case "move_in": return t.tr("Mover: entra en este grupo")
        default: return t.tr("Añadir una batería nueva")
        }
    }

    public static func caseHelp(_ caseName: String, _ t: Translator) -> String {
        switch caseName {
        case "short": return t.tr("Se quita un rato (de 10 minutos a unas horas) y se vuelve a poner la misma.")
        case "long": return t.tr("Se quita por mucho tiempo, o para siempre. El grupo sigue con una menos y la batería queda retirada en el libro, con su historial.")
        case "swap": return t.tr("Se quita una y se pone otra distinta en su lugar. Hay que leer el código QR de la nueva.")
        case "move_out": return t.tr("Se saca la batería de este grupo para ponerla en otro grupo u otro nodo. Después se abre la segunda sesión en el destino.")
        case "move_in": return t.tr("La batería que salió de otro grupo entra en este. Hay que leer su código QR.")
        default: return t.tr("Se añade una batería sin quitar ninguna. Hay que leer el código QR de la nueva.")
        }
    }

    public static func phaseName(_ phase: String, _ t: Translator) -> String {
        switch phase {
        case "preparing": return t.tr("Preparando")
        case "group_off": return t.tr("Grupo apagado")
        case "removed": return t.tr("Batería fuera")
        case "rewired": return t.tr("Cables cambiados")
        case "group_on": return t.tr("Grupo encendido")
        case "verifying": return t.tr("Comprobando series")
        case "awaiting_answer": return t.tr("Espera tu respuesta")
        case "closed": return t.tr("Cerrada")
        case "cancelled": return t.tr("Cancelada")
        default: return t.trf("Estado desconocido (%s)", phase)
        }
    }

    public static func instruction(_ phase: String, _ t: Translator) -> String {
        switch phase {
        case "preparing": return t.tr("Lee los avisos y apaga el grupo cuando estés listo.")
        case "group_off": return t.tr("Apaga el grupo y confírmalo. Mientras esté apagado, todo el grupo queda sin datos por mantenimiento.")
        case "removed": return t.tr("Haz el trabajo en la batería. Si cambias los cables de comunicación, marca el paso de cables; si no, enciende el grupo.")
        case "rewired": return t.tr("Cuando los cables estén bien, enciende el grupo. Si hace falta quitar o poner otra, vuelve al paso anterior.")
        case "group_on": return t.tr("Enciende el grupo y espera a que la maestra vuelva a informar.")
        case "verifying": return t.tr("El nodo compara las series que ve con las que esperaba.")
        case "awaiting_answer": return t.tr("El nodo ve algo distinto de lo esperado y pregunta. No da de alta nada por su cuenta.")
        default: return ""
        }
    }

    public static func stepName(_ target: String, _ t: Translator) -> String {
        switch target {
        case "group_off": return t.tr("He apagado el grupo")
        case "removed": return t.tr("Ya está fuera la batería")
        case "rewired": return t.tr("He cambiado los cables")
        case "group_on": return t.tr("He encendido el grupo")
        default: return t.tr("Comprobar ahora")
        }
    }

    public static func warning(_ code: String, _ t: Translator) -> String {
        switch code {
        case "current_flowing": return t.tr("Puede circular corriente: no desconectes bajo carga.")
        case "master_removal": return t.tr("Es la maestra: mientras no haya maestra, todo el grupo deja de informar.")
        case "chain_cut": return t.tr("Quitar una del medio corta la cadena: las de detrás dejan de leerse.")
        case "power_cycle_required": return t.tr("Tras cualquier cambio en la cadena hay que apagar y encender el grupo.")
        case "bridge_possible": return t.tr("Se puede puentear el cable de comunicación para seguir leyendo las demás.")
        default: return t.tr("Al volver a conectarla, su tensión debe ser parecida a la del grupo.")
        }
    }

    public static func question(_ question: String, _ t: Translator) -> String {
        switch question {
        case "overdue": return t.tr("Se pasó el tiempo previsto. ¿Sigues esperando o la dejas retirada?")
        case "serial_new": return t.tr("Aparece una serie nueva que no esperaba. ¿Es la batería nueva?")
        case "serial_missing": return t.tr("Falta una serie que esperaba. ¿Falta una batería o es el cable?")
        case "count_mismatch": return t.tr("El número de baterías no coincide con el esperado.")
        case "serial_conflict": return t.tr("Conflicto de serie: hay dos baterías con la misma serie. No se da de alta ninguna.")
        case "voltage_mismatch": return t.tr("La tensión de la batería es distinta de la del grupo.")
        default: return t.tr("Revisa el cable de comunicación.")
        }
    }

    public static func answerName(_ answer: String, _ t: Translator) -> String {
        switch answer {
        case "keep_waiting": return t.tr("Seguir esperando")
        case "leave_retired": return t.tr("Dejarla retirada")
        case "new_battery": return t.tr("Es la batería nueva")
        case "missing_battery": return t.tr("Falta una batería")
        case "accept_voltage": return t.tr("Aceptar la tensión")
        default: return t.tr("Revisaré el cable")
        }
    }

    public static func outcomeName(_ outcome: String?, _ t: Translator) -> String {
        switch outcome {
        case "reinstated": return t.tr("Vuelve a su sitio")
        case "retired": return t.tr("Queda retirada")
        case "replaced": return t.tr("Sustituida")
        case "added": return t.tr("Añadida")
        case "moved_out": return t.tr("Sale hacia otro grupo")
        case "moved_in": return t.tr("Entra desde otro grupo")
        default: return t.tr("Terminada")
        }
    }

    public static func statusName(_ status: String, _ t: Translator) -> String {
        switch status {
        case "installed": return t.tr("Instalada")
        case "in_service": return t.tr("En mantenimiento")
        case "in_transit": return t.tr("En tránsito")
        case "retired": return t.tr("Retirada")
        default: return t.trf("Estado desconocido (%s)", status)
        }
    }

    public static func eventName(_ kind: String, _ t: Translator) -> String {
        switch kind {
        case "installed": return t.tr("Instalada")
        case "service_start": return t.tr("Empieza el mantenimiento")
        case "service_end": return t.tr("Termina el mantenimiento")
        case "replaced_by": return t.tr("Sustituida por")
        case "replaces": return t.tr("Sustituye a")
        case "retired": return t.tr("Retirada")
        case "reinstated": return t.tr("Vuelve a instalarse")
        case "moved": return t.tr("Movida")
        default: return t.tr("Nota")
        }
    }

    public static func problem(_ problem: String, _ t: Translator) -> String {
        switch problem {
        case "slot_other_group": return t.tr("La pegatina del hueco es de otro grupo.")
        case "slot_other_position": return t.tr("La pegatina del hueco es de otra posición.")
        case "battery_other_serial": return t.tr("La batería leída tiene otra serie que la elegida.")
        case "battery_other_brand": return t.tr("La batería leída es de otra marca que la elegida.")
        default: return t.trf("Problema desconocido (%s).", problem)
        }
    }

    public static func newBattery(_ reason: String?, _ t: Translator) -> String {
        switch reason {
        case "no_scan": return t.tr("Lee primero el código QR de la batería nueva.")
        case "not_battery": return t.tr("Ese código no es el de una batería.")
        case "unsendable": return t.tr("La serie de ese código no cabe en el contrato: no se puede registrar.")
        case "already_in_group": return t.tr("Esa batería ya está en el grupo.")
        case "serial_conflict": return t.tr("Conflicto de serie: otra batería ya tiene esa serie. No se da de alta ninguna.")
        case "other_battery": return t.tr("Esa no es la batería que salió del otro grupo: lee su pegatina.")
        default: return ""
        }
    }

    public static func refusal(_ code: String, _ t: Translator) -> String {
        switch code {
        case "service_disabled", "disabled": return t.tr("El modo mantenimiento está apagado: en el servidor, o en el nodo.")
        case "elevation_required": return t.tr("Hace falta la contraseña o el código de nuevo.")
        case "busy": return t.tr("Ese grupo ya tiene una sesión abierta.")
        case "unknown_device", "unknown_port": return t.tr("Ningún grupo de baterías con ese nombre está informando.")
        case "qr_required": return t.tr("La batería nueva solo se da de alta leyendo su código QR.")
        case "administrator_needed": return t.tr("Esto solo lo puede hacer un administrador.")
        case "service_session_open": return t.tr("Ese grupo está en mantenimiento: no se admiten escrituras ni cambios de ajustes del puerto.")
        case "invalid_request", "invalid": return t.tr("Revisa el grupo, la batería y los campos de la orden.")
        case "no_session": return t.tr("Esa sesión ya no existe.")
        case "wrong_phase": return t.tr("Ese paso no toca todavía.")
        case "not_ready": return t.tr("El nodo aún no está listo.")
        case "rate_limited": return t.tr("Demasiadas órdenes en un minuto. Espera un poco.")
        case "mqtt_unavailable": return t.tr("El broker no está conectado, así que no se pudo enviar la orden.")
        default: return t.tr("No se pudo completar.")
        }
    }

    public static func link(_ warning: String?, _ t: Translator) -> String {
        switch warning {
        case "no_partner": return t.tr("La batería salió y ninguna sesión la ha recibido todavía: está en tránsito.")
        case "partner_open": return t.tr("La otra mitad del movimiento sigue abierta.")
        case "partner_cancelled": return t.tr("Se canceló la otra mitad: la batería sigue en tránsito.")
        default: return ""
        }
    }

    public static func errorText(_ error: Error, _ t: Translator) -> String {
        if let api = error as? ArmorApiError { return refusal(api.code, t) }
        return t.tr("No se pudo completar.")
    }

    public static func orderState(_ order: ServiceOrder, _ t: Translator) -> String {
        switch order.state {
        case "waiting": return t.tr("Orden enviada: esperando la respuesta del nodo…")
        case "accepted": return t.tr("El nodo aceptó la orden.")
        case "refused": return t.trf("El nodo rechazó la orden (%s).", order.refusal ?? "-")
        default: return t.tr("El nodo no contestó a la orden.")
        }
    }
}
