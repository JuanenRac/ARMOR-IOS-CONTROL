// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
import XCTest
@testable import ArmorCore

/// The exact words of the battery service mode: the phrase each code gets, what an unknown code falls back to, the codes that share a phrase and the translation of a phrase with a hole.
final class BatteryServiceTextTests: XCTestCase {
    private func order(_ state: String, refusal: String? = nil) -> ServiceOrder {
        ServiceOrder(id: "o1", node: "solar-1", device: "battery-1", op: "start", sessionId: "s1", state: state, refusal: refusal, busyBy: nil, atMs: 1, by: "ana")
    }

    func testEveryCaseHasItsOwnNameAndHelpAndAnUnknownOneIsTheAdditionOfABattery() {
        let t = plain("es")
        let names = ServicePhases.allCases.map { BatteryServiceText.caseName($0, t) }
        let helps = ServicePhases.allCases.map { BatteryServiceText.caseHelp($0, t) }
        XCTAssertEqual(Set(names).count, ServicePhases.allCases.count)
        XCTAssertEqual(Set(helps).count, ServicePhases.allCases.count)
        XCTAssertEqual(BatteryServiceText.caseName("short", t), "Corto: la misma batería vuelve")
        XCTAssertEqual(BatteryServiceText.caseName("add", t), "Añadir una batería nueva")
        XCTAssertEqual(BatteryServiceText.caseName("something new", t), BatteryServiceText.caseName("add", t))
        XCTAssertEqual(BatteryServiceText.caseHelp("", t), BatteryServiceText.caseHelp("add", t))
    }

    func testEveryPhaseHasItsOwnNameAndAnUnknownOneIsSaidAsUnknown() {
        let t = plain("es")
        XCTAssertEqual(Set(ServicePhases.all.map { BatteryServiceText.phaseName($0, t) }).count, ServicePhases.all.count)
        XCTAssertEqual(BatteryServiceText.phaseName("cancelled", t), "Cancelada")
        XCTAssertEqual(BatteryServiceText.phaseName("nonsense", t), "Estado desconocido (nonsense)")
        XCTAssertEqual(BatteryServiceText.phaseName("closed", t), "Cerrada")
    }

    func testTheClosedAndCancelledPhasesHaveNoInstructionAndTheOthersDo() {
        let t = plain("es")
        XCTAssertEqual(BatteryServiceText.instruction("closed", t), "")
        XCTAssertEqual(BatteryServiceText.instruction("cancelled", t), "")
        XCTAssertEqual(BatteryServiceText.instruction("nonsense", t), "")
        XCTAssertEqual(BatteryServiceText.instruction("preparing", t), "Lee los avisos y apaga el grupo cuando estés listo.")
        let spoken = ServicePhases.all.filter { !BatteryServiceText.instruction($0, t).isEmpty }
        XCTAssertEqual(spoken, Array(ServicePhases.all.dropLast(2)))
    }

    func testTheStepNamesAreOnePerTargetAndAnUnknownStepIsTheCheckNow() {
        let t = plain("es")
        XCTAssertEqual(Set(ServicePhases.stepTargets.map { BatteryServiceText.stepName($0, t) }).count, ServicePhases.stepTargets.count)
        XCTAssertEqual(BatteryServiceText.stepName("verifying", t), "Comprobar ahora")
        XCTAssertEqual(BatteryServiceText.stepName("nonsense", t), "Comprobar ahora")
        XCTAssertEqual(BatteryServiceText.stepName("group_off", t), "He apagado el grupo")
    }

    func testAnUnknownWarningQuestionAnswerStatusEventAndProblemFallBackToTheirLastPhrase() {
        let t = plain("es")
        XCTAssertEqual(BatteryServiceText.warning("nonsense", t), "Al volver a conectarla, su tensión debe ser parecida a la del grupo.")
        XCTAssertEqual(BatteryServiceText.question("nonsense", t), "Revisa el cable de comunicación.")
        XCTAssertEqual(BatteryServiceText.answerName("nonsense", t), "Revisaré el cable")
        XCTAssertEqual(BatteryServiceText.statusName("nonsense", t), "Estado desconocido (nonsense)")
        XCTAssertEqual(BatteryServiceText.statusName("retired", t), "Retirada")
        XCTAssertEqual(BatteryServiceText.statusName("installed", t), "Instalada")
        XCTAssertEqual(BatteryServiceText.eventName("nonsense", t), "Nota")
        XCTAssertEqual(BatteryServiceText.eventName("installed", t), "Instalada")
        XCTAssertEqual(BatteryServiceText.problem("nonsense", t), "Problema desconocido (nonsense).")
        XCTAssertEqual(BatteryServiceText.problem("battery_other_brand", t), "La batería leída es de otra marca que la elegida.")
        XCTAssertEqual(BatteryServiceText.problem("slot_other_group", t), "La pegatina del hueco es de otro grupo.")
    }

    func testTheOutcomeOfASessionThatHasNoneYetIsFinished() {
        let t = plain("es")
        XCTAssertEqual(BatteryServiceText.outcomeName(nil, t), "Terminada")
        XCTAssertEqual(BatteryServiceText.outcomeName("nonsense", t), "Terminada")
        XCTAssertEqual(BatteryServiceText.outcomeName("added", t), "Añadida")
    }

    func testTheReasonsOfANewBatteryAreToldAndNoReasonIsSilence() {
        let t = plain("es")
        for reason in ["no_scan", "not_battery", "unsendable", "already_in_group", "serial_conflict", "other_battery"] {
            XCTAssertFalse(BatteryServiceText.newBattery(reason, t).isEmpty, reason)
        }
        XCTAssertEqual(BatteryServiceText.newBattery(nil, t), "")
        XCTAssertEqual(BatteryServiceText.newBattery("nonsense", t), "")
        XCTAssertEqual(BatteryServiceText.newBattery("not_battery", t), "Ese código no es el de una batería.")
    }

    func testTheCodesThatShareAPhraseSayTheSameAndAnUnknownRefusalIsToldPlainly() {
        let t = plain("es")
        XCTAssertEqual(BatteryServiceText.refusal("service_disabled", t), BatteryServiceText.refusal("disabled", t))
        XCTAssertEqual(BatteryServiceText.refusal("unknown_device", t), BatteryServiceText.refusal("unknown_port", t))
        XCTAssertEqual(BatteryServiceText.refusal("invalid_request", t), BatteryServiceText.refusal("invalid", t))
        XCTAssertEqual(BatteryServiceText.refusal("nonsense", t), "No se pudo completar.")
        XCTAssertEqual(BatteryServiceText.refusal("", t), "No se pudo completar.")
        XCTAssertEqual(BatteryServiceText.refusal("rate_limited", t), "Demasiadas órdenes en un minuto. Espera un poco.")
        XCTAssertEqual(BatteryServiceText.refusal("mqtt_unavailable", t), "El broker no está conectado, así que no se pudo enviar la orden.")
    }

    func testAnErrorThatIsNotOfTheServerIsToldPlainlyAndOneWithoutCodeToo() {
        let t = plain("es")
        struct Other: Error {}
        XCTAssertEqual(BatteryServiceText.errorText(Other(), t), "No se pudo completar.")
        XCTAssertEqual(BatteryServiceText.errorText(ArmorApiError(message: "x", status: 500), t), "No se pudo completar.")
        XCTAssertEqual(BatteryServiceText.errorText(ArmorApiError(message: "x", status: 429, body: "{\"code\":\"rate_limited\"}"), t), BatteryServiceText.refusal("rate_limited", t))
    }

    func testTheStateOfAnOrderIsToldAndTheRefusalIsPutInItsHole() {
        let t = plain("es")
        XCTAssertEqual(BatteryServiceText.orderState(order("waiting"), t), "Orden enviada: esperando la respuesta del nodo…")
        XCTAssertEqual(BatteryServiceText.orderState(order("accepted"), t), "El nodo aceptó la orden.")
        XCTAssertEqual(BatteryServiceText.orderState(order("refused", refusal: "busy"), t), "El nodo rechazó la orden (busy).")
        XCTAssertEqual(BatteryServiceText.orderState(order("refused"), t), "El nodo rechazó la orden (-).")
        XCTAssertEqual(BatteryServiceText.orderState(order("timeout"), t), "El nodo no contestó a la orden.")
    }

    func testAPhraseIsGivenInTheLanguageChosenAndInSpanishWhereTheTableLacksIt() {
        let table = ["Preparando": "Preparing", "El nodo rechazó la orden (%s).": "The node refused the order (%s)."]
        let t = Translator(language: "en", loader: { _ in table })
        XCTAssertEqual(BatteryServiceText.phaseName("preparing", t), "Preparing")
        XCTAssertEqual(BatteryServiceText.phaseName("closed", t), "Cerrada")
        XCTAssertEqual(BatteryServiceText.orderState(order("refused", refusal: "busy"), t), "The node refused the order (busy).")
        t.select("es")
        XCTAssertEqual(BatteryServiceText.phaseName("preparing", t), "Preparando")
    }
}
