// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
import XCTest
@testable import ArmorCore

/// The energy installation, its comparison and the silenced batteries, read as the contract of ARMOR-COMMON describes them.
final class EnergyTopologyTests: XCTestCase {
    private func json(_ text: String) throws -> JSON { try XCTUnwrap(JSONSerialization.jsonObject(with: Data(text.utf8)) as? JSON) }

    private func installation() throws -> EnergyTopologyView {
        let text = #"{"revision":2,"effective_from":"2030-01-01T10:00:00.000Z","saved_by":"admin","history":[],"#
            + #""topology":{"groups":[{"id":"g","name":"House","inverters":["i"],"members":[{"source":"n/stack","serial":"S1"}]}],"#
            + #""inverters":[{"id":"i","name":"Hybrid","paths":[{"source":"n/inv"},{"source":"n/inv2"}],"prefer":{"pv":"n/inv2"}}]},"#
            + #""sources":[{"kind":"battery","source":"n/stack","last_seen":"x"},{"kind":"battery","source":"n/stack/2","last_seen":"x"},{"kind":"battery","source":"n/other","name":"Spare","last_seen":"x"},"#
            + #"{"kind":"inverter","source":"n/inv","name":"East","last_seen":"x"},{"kind":"inverter","source":"n/new","last_seen":"x"}],"#
            + #""warnings":[{"code":"unassigned","kind":"battery","source":"n/other"},{"code":"moved","kind":"inverter","source":"n/inv2","was":"n/old"}]}"#
        return try XCTUnwrap(EnergyTopologyParser.view(try json(text)))
    }

    func testTheInstallationKeepsGroupsInvertersPathsAndWarnings() throws {
        let view = try installation()
        XCTAssertEqual(view.effectiveFrom, "2030-01-01T10:00:00.000Z")
        XCTAssertEqual(view.groups.first?.members.map(\.source), ["n/stack"])
        XCTAssertEqual(view.groups.first?.members.first?.serial, "S1")
        XCTAssertEqual(view.inverters.first?.prefer, ["pv": "n/inv2"])
        XCTAssertEqual(view.inverters.first?.paths.map(\.source), ["n/inv", "n/inv2"])
        XCTAssertEqual(view.warnings.last?.was, "n/old")
        XCTAssertEqual(view.nameOf("inverter", "n/inv"), "East \u{00B7} n/inv")
        XCTAssertEqual(view.nameOf("inverter", "n/new"), "n/new")
        XCTAssertEqual(view.inverterName("i"), "Hybrid")
        XCTAssertNil(EnergyTopologyParser.view([:]))
        XCTAssertEqual(EnergyTopologyParser.view(try json(#"{"effective_from":null,"topology":{"groups":[],"inverters":[]}}"#))?.effectiveFrom, "")
    }

    func testWhatNobodyOwnsIsListedAndAModuleOfAnAssignedStackIsNot() throws {
        XCTAssertEqual(try installation().loose().map(\.source), ["n/other", "n/new"])
    }

    func testTheComparisonIsReadWithItsVerdictAndTheDisagreeingPaths() throws {
        let text = #"{"from":"a","to":"b","checks":[{"groups":["g"],"inverters":["i"],"hours_compared":10,"group_charge_wh":100,"inverter_charge_wh":150,"group_discharge_wh":5,"inverter_discharge_wh":6,"verdict":"mismatch"}],"#
            + #""paths":[{"inverter":"i","hours_compared":10,"hours_disagree":3}]}"#
        let answer = try XCTUnwrap(EnergyTopologyParser.check(try json(text)))
        XCTAssertEqual(answer.checks.first?.verdict, "mismatch")
        XCTAssertEqual(answer.checks.first?.inverterChargeWh ?? 0, 150, accuracy: 0.001)
        XCTAssertEqual(answer.paths.first?.hoursDisagree, 3)
        XCTAssertNil(EnergyTopologyParser.check([:]))
    }

    func testTheSilencedBatteriesAreReadAndAnEntryWithoutIdIsDropped() throws {
        let list = SolarExtraParser.silenced(try json(#"{"settings":{},"defaults":{},"silenced":[{"id":"n/b","since":"2030-01-01T10:00:00.000Z","by":"admin"},{"id":"","since":"x","by":"y"},{"id":"n/b/2","since":"x","by":"op"}]}"#))
        XCTAssertEqual(list.map(\.id), ["n/b", "n/b/2"])
        XCTAssertEqual(list.first?.by, "admin")
        XCTAssertTrue(SolarExtraParser.silenced([:]).isEmpty)
    }
}
