// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
import XCTest
@testable import ArmorCore

/// The energy installation at its edges: names that are missing, entries that are left out, what counts as loose, the words of the warnings and the comparison that is partly empty.
final class EnergyTopologyEdgeTests: XCTestCase {
    private func json(_ text: String) throws -> JSON { try XCTUnwrap(JSONSerialization.jsonObject(with: Data(text.utf8)) as? JSON) }

    func testAGroupAndAnInverterWithoutNameAreCalledByTheirIdAndAnUnknownIdIsItself() throws {
        let view = try XCTUnwrap(EnergyTopologyParser.view(try json(#"{"topology":{"groups":[{"id":"g1","name":"","inverters":[],"members":[]},{"id":"g2","name":"Garage"}],"inverters":[{"id":"i1"},{"id":"i2","name":"Roof"}]},"sources":[],"warnings":[]}"#)))
        XCTAssertEqual(view.groups.map(\.name), ["g1", "Garage"])
        XCTAssertEqual(view.inverters.map(\.name), ["i1", "Roof"])
        XCTAssertEqual(view.groupName("g2"), "Garage")
        XCTAssertEqual(view.groupName("nope"), "nope")
        XCTAssertEqual(view.inverterName("i2"), "Roof")
        XCTAssertEqual(view.inverterName("nope"), "nope")
        XCTAssertEqual(view.effectiveFrom, "")
    }

    func testEntriesWithoutSourceAndPreferencesWithoutPathAreLeftOut() throws {
        let text = #"{"topology":{"groups":[{"id":"g","members":[{"source":"","serial":"S0"},{"source":"n/a","serial":"S1"},{"source":"n/b"}],"inverters":["i","",7]}],"#
            + #""inverters":[{"id":"i","paths":[{"source":""},{"source":"n/i"}],"prefer":{"pv":"n/i","load":"","grid":5}}]},"#
            + #""sources":[{"kind":"battery","source":""},{"kind":"battery","source":"n/a","serial":"S1"}],"#
            + #""warnings":[{"code":"silent","kind":"battery","source":""},{"code":"silent","kind":"battery","source":"n/a"}]}"#
        let view = try XCTUnwrap(EnergyTopologyParser.view(try json(text)))
        XCTAssertEqual(view.groups.first?.members.map(\.source), ["n/a", "n/b"])
        XCTAssertEqual(view.groups.first?.members.map(\.serial), ["S1", ""])
        XCTAssertEqual(view.groups.first?.inverters, ["i"])
        XCTAssertEqual(view.inverters.first?.paths.map(\.source), ["n/i"])
        XCTAssertEqual(view.inverters.first?.prefer, ["pv": "n/i"])
        XCTAssertEqual(view.sources.map(\.source), ["n/a"])
        XCTAssertEqual(view.sources.first?.serial, "S1")
        XCTAssertEqual(view.warnings.count, 1)
        XCTAssertEqual(view.warnings.first?.was, "")
    }

    func testTheNameOfASourceNeedsItsKindAndASourceWithAnEmptyNameIsToldByItsAddress() throws {
        let view = try XCTUnwrap(EnergyTopologyParser.view(try json(#"{"topology":{},"sources":[{"kind":"battery","source":"n/x","name":"Spare"},{"kind":"battery","source":"n/y","name":""}],"warnings":[]}"#)))
        XCTAssertEqual(view.nameOf("battery", "n/x"), "Spare \u{00B7} n/x")
        XCTAssertEqual(view.nameOf("inverter", "n/x"), "n/x")
        XCTAssertEqual(view.nameOf("battery", "n/y"), "n/y")
        XCTAssertEqual(view.nameOf("battery", "n/unknown"), "n/unknown")
    }

    func testLooseSourcesLeaveOutWhatHasAPlaceAndAModuleOfAStackThatHasOneAsAWhole() throws {
        let text = #"{"topology":{"groups":[{"id":"g","name":"G","inverters":[],"members":[{"source":"n/s/2"},{"source":"n/q"}]}],"#
            + #""inverters":[{"id":"i","name":"I","paths":[{"source":"n/inv"}]}]},"#
            + #""sources":[{"kind":"battery","source":"n/s/2"},{"kind":"battery","source":"n/s/3"},{"kind":"battery","source":"n/t"},"#
            + #"{"kind":"inverter","source":"n/inv"},{"kind":"inverter","source":"n/inv9"},{"kind":"battery","source":"n/q/1"},{"kind":"battery","source":"n/q"}],"warnings":[]}"#
        let view = try XCTUnwrap(EnergyTopologyParser.view(try json(text)))
        XCTAssertEqual(view.loose().map(\.source), ["n/s/3", "n/t", "n/inv9"])
    }

    func testAnInstallationWithNothingDeclaredHasEveryHeardSourceLoose() throws {
        let view = try XCTUnwrap(EnergyTopologyParser.view(try json(#"{"topology":{"groups":[],"inverters":[]},"sources":[{"kind":"battery","source":"n/a"},{"kind":"inverter","source":"n/b"}]}"#)))
        XCTAssertEqual(view.loose().map(\.source), ["n/a", "n/b"])
        XCTAssertTrue(view.groups.isEmpty)
        XCTAssertTrue(view.warnings.isEmpty)
    }

    func testTheWordsOfTheWarningsTheMagnitudesAndTheVerdictsAndTheCodeThatIsUnknown() {
        let t = plain("es")
        XCTAssertEqual(EnergyTopologyParser.warningText("unassigned", t), "Detectada y sin asignar")
        XCTAssertEqual(EnergyTopologyParser.warningText("serial_changed", t), "En este sitio hay otro número de serie")
        XCTAssertEqual(EnergyTopologyParser.warningText("moved", t), "Cambió de puerto (se le sigue)")
        XCTAssertEqual(EnergyTopologyParser.warningText("silent", t), "Declarada y callada hace más de una hora")
        XCTAssertEqual(EnergyTopologyParser.warningText("new_code", t), "new_code")
        XCTAssertEqual(EnergyTopologyParser.magnitudeText("pv", t), "Camino para los paneles")
        XCTAssertEqual(EnergyTopologyParser.magnitudeText("load", t), "Camino para la casa")
        XCTAssertEqual(EnergyTopologyParser.magnitudeText("battery", t), "Camino para la batería")
        XCTAssertEqual(EnergyTopologyParser.magnitudeText("grid", t), "Camino para la red")
        XCTAssertEqual(EnergyTopologyParser.magnitudeText("heat", t), "heat")
        XCTAssertEqual(EnergyTopologyParser.verdictText("ok", t), "cuadra")
        XCTAssertEqual(EnergyTopologyParser.verdictText("mismatch", t), "no cuadra: revise la asignación")
        XCTAssertEqual(EnergyTopologyParser.verdictText("", t), "faltan horas completas")
        XCTAssertEqual(EnergyTopologyParser.verdictText("something new", t), "faltan horas completas")
    }

    func testTheWordsAreGivenInTheLanguageChosen() {
        let t = Translator(language: "en", loader: { _ in ["cuadra": "adds up"] })
        XCTAssertEqual(EnergyTopologyParser.verdictText("ok", t), "adds up")
        XCTAssertEqual(EnergyTopologyParser.verdictText("mismatch", t), "no cuadra: revise la asignación")
    }

    func testAnAnswerWithoutAListOfChecksIsNothingAndAnEmptyListIsAnAnswerWithNothingInIt() throws {
        XCTAssertNil(EnergyTopologyParser.check(try json(#"{"checks":"none"}"#)))
        XCTAssertNil(EnergyTopologyParser.check(try json(#"{"paths":[]}"#)))
        let empty = try XCTUnwrap(EnergyTopologyParser.check(try json(#"{"checks":[]}"#)))
        XCTAssertTrue(empty.checks.isEmpty)
        XCTAssertTrue(empty.paths.isEmpty)
    }

    func testAComparisonWithMissingFiguresTakesZeroAndEmptyNamesAreLeftOut() throws {
        let text = #"{"checks":[{"groups":["g","",3],"inverters":[],"verdict":"ok"}],"paths":[{"inverter":"i"}]}"#
        let answer = try XCTUnwrap(EnergyTopologyParser.check(try json(text)))
        let check = try XCTUnwrap(answer.checks.first)
        XCTAssertEqual(check.groups, ["g"])
        XCTAssertTrue(check.inverters.isEmpty)
        XCTAssertEqual(check.hoursCompared, 0)
        XCTAssertEqual(check.groupChargeWh, 0, accuracy: 0.0001)
        XCTAssertEqual(check.inverterChargeWh, 0, accuracy: 0.0001)
        XCTAssertEqual(check.groupDischargeWh, 0, accuracy: 0.0001)
        XCTAssertEqual(check.inverterDischargeWh, 0, accuracy: 0.0001)
        XCTAssertEqual(check.verdict, "ok")
        XCTAssertEqual(answer.paths, [EnergyPathCheck(inverter: "i", hoursCompared: 0, hoursDisagree: 0)])
    }
}
