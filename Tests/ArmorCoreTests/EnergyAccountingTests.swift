// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
import XCTest
@testable import ArmorCore

/// The energy accounting read as the contract of ARMOR-COMMON describes it: a figure nobody reported stays missing, the bars stack what was given above the line and what was taken below it.
final class EnergyAccountingTests: XCTestCase {
    private func json(_ text: String) throws -> JSON { try XCTUnwrap(JSONSerialization.jsonObject(with: Data(text.utf8)) as? JSON) }
    private func bucket(_ values: [String: Double]) -> EnergyBucket { EnergyBucket(start: "2030-01-01T00:00:00.000Z", end: "2030-01-01T01:00:00.000Z", coveragePct: 100, partial: false, values: values) }

    func testTheSubjectsKeepTheirKindAndALeftOverEntryIsDropped() throws {
        let root = try json("{\"subjects\":[{\"kind\":\"battery\",\"id\":\"n/b\",\"name\":\"Bank\"},{\"kind\":\"weird\",\"id\":\"x\"},{\"kind\":\"grid\",\"id\":\"\"},{\"kind\":\"inverter\",\"id\":\"n/i\"}],\"retention_years\":5}")
        let subjects = EnergyParser.subjects(root)
        XCTAssertEqual(subjects, [EnergySubject(kind: "battery", id: "n/b", name: "Bank"), EnergySubject(kind: "inverter", id: "n/i", name: "")])
        XCTAssertEqual(EnergyMath.choices(subjects).map(\.value), ["battery:total", "battery:n/b", "inverter:total", "inverter:n/i"])
    }

    func testTheDeclaredGroupsInvertersAndWhatNobodyOwnsAreOfferedAndNamed() {
        let subjects = [EnergySubject(kind: "battery", id: "n/b", name: "Bank"), EnergySubject(kind: "inverter", id: "n/i", name: ""), EnergySubject(kind: "grid", id: "m", name: "")]
        let topology = EnergyTopologyView(effectiveFrom: "", groups: [TopologyGroup(id: "casa-1", name: "Casa 1", inverters: [], members: [])],
                                          inverters: [TopologyInverter(id: "inv-1", name: "Axpert", paths: [], prefer: [:])], sources: [], warnings: [])
        let choices = EnergyMath.choices(subjects, topology: topology)
        XCTAssertEqual(choices.map(\.value), ["battery:total", "battery:@casa-1", "battery:@unassigned", "battery:n/b", "inverter:total", "inverter:@inv-1", "inverter:@unassigned", "inverter:n/i", "grid:total", "grid:m"])
        let spanish = Translator(language: "es")
        let labels = [1, 2, 3, 5, 6, 7].map { EnergyMath.choiceLabel(kind: choices[$0].kind, subject: choices[$0].subject, subjects: subjects, topology: topology, spanish) }
        XCTAssertEqual(labels, ["Grupo: Casa 1", "Baterías sin asignar", "Bank", "Inversor: Axpert", "Inversores sin asignar", "n/i"])
        let nothingDeclared = EnergyTopologyView(effectiveFrom: "", groups: [], inverters: [], sources: [], warnings: [])
        XCTAssertEqual(EnergyMath.choices(subjects, topology: nothingDeclared).map(\.value), EnergyMath.choices(subjects).map(\.value))
        XCTAssertTrue(EnergyMath.choices([], topology: topology).isEmpty)
    }

    func testAFigureNobodyReportedIsMissingAndNeverZero() throws {
        let text = "{\"kind\":\"battery\",\"subject\":\"total\",\"step\":\"1h\",\"basis\":{\"charge_wh\":\"integrated\"},\"extras\":{\"round_trip_pct\":null},\"from\":\"a\",\"to\":\"b\",\"coverage_pct\":50,\"partial\":true,"
            + "\"totals\":{\"charge_wh\":120.5,\"discharge_wh\":null},\"buckets\":[{\"start\":\"2030-01-01T00:00:00.000Z\",\"end\":\"2030-01-01T01:00:00.000Z\",\"coverage_pct\":50,\"sources\":1,\"sources_expected\":2,\"partial\":true,\"values\":{\"charge_wh\":120.5,\"discharge_wh\":null}}],"
            + "\"previous\":{\"from\":\"a\",\"to\":\"b\",\"coverage_pct\":100,\"partial\":false,\"totals\":{\"charge_wh\":100},\"buckets\":[]}}"
        let answer = try XCTUnwrap(EnergyParser.answer(try json(text)))
        XCTAssertEqual(try XCTUnwrap(answer.series.totals["charge_wh"]), 120.5, accuracy: 0.0001)
        XCTAssertNil(answer.series.totals["discharge_wh"])
        XCTAssertNil(answer.extras["round_trip_pct"])
        XCTAssertTrue(answer.series.partial)
        XCTAssertEqual(answer.basis["charge_wh"], "integrated")
        XCTAssertNotNil(answer.previous)
        XCTAssertEqual(EnergyMath.changePct(150, 100), 50)
        XCTAssertNil(EnergyMath.changePct(150, 0))
        XCTAssertNil(EnergyMath.changePct(nil, 100))
        XCTAssertNil(EnergyParser.answer(try json("{\"kind\":\"weird\",\"buckets\":[]}")))
        XCTAssertNil(EnergyParser.answer(try json("{\"kind\":\"battery\"}")))
    }

    func testTheBarsStackWhatWasGivenAboveTheLineAndWhatWasTakenBelowIt() {
        let layout = EnergyMath.layout(kind: "battery", buckets: [bucket(["discharge_wh": 100, "charge_wh": 50]), bucket(["charge_wh": 0])], width: 200, height: 150)
        XCTAssertEqual(layout.zero, 100, accuracy: 0.001)
        let first = layout.bars[0].segments
        XCTAssertEqual(first.first { $0.key == "discharge_wh" }?.y ?? -1, 0, accuracy: 0.001)
        XCTAssertEqual(first.first { $0.key == "discharge_wh" }?.height ?? -1, 100, accuracy: 0.001)
        XCTAssertEqual(first.first { $0.key == "charge_wh" }?.y ?? -1, 100, accuracy: 0.001)
        XCTAssertEqual(first.first { $0.key == "charge_wh" }?.height ?? -1, 50, accuracy: 0.001)
        XCTAssertTrue(layout.bars[1].segments.isEmpty)
        XCTAssertEqual(layout.bars[0].x, 10, accuracy: 0.001)
        XCTAssertEqual(layout.bars[0].width, 80, accuracy: 0.001)
    }

    func testTheStepsOfARangeNeverAskMoreThanTheServerAnswers() throws {
        XCTAssertEqual(EnergyMath.stepsFor(try XCTUnwrap(EnergyMath.ranges.first { $0.id == "1h" })), ["1h"])
        XCTAssertEqual(EnergyMath.stepsFor(try XCTUnwrap(EnergyMath.ranges.first { $0.id == "1y" })), ["6h", "24h", "7d", "month"])
        XCTAssertTrue(EnergyMath.ranges.allSatisfy { EnergyMath.stepsFor($0).contains($0.step) })
    }

    func testTheFiguresAreWrittenAsAPersonReadsThemAndAMissingOneIsADash() {
        XCTAssertEqual(EnergyMath.format(1500, "Wh"), "1.50 kWh")
        XCTAssertEqual(EnergyMath.format(820, "Wh"), "820 Wh")
        XCTAssertEqual(EnergyMath.format(7200, "s"), "2 h 00 min")
        XCTAssertEqual(EnergyMath.format(nil, "Wh"), "\u{2013}")
        XCTAssertEqual(EnergyMath.format(53.5, "Ah"), "53.5 Ah")
    }
}
