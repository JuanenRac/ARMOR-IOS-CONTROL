// ARMOR-IOS-CONTROL - the exact limits and the failures of the energy accounting: figures at the edge of a unit, missing and not finite numbers, answers that are not what they should be.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>. GPL-3.0-or-later.
import Foundation
import XCTest
@testable import ArmorCore

final class EnergyEdgeTests: XCTestCase {
    private let t = plain()
    private func json(_ text: String) throws -> JSON { try XCTUnwrap(JSONSerialization.jsonObject(with: Data(text.utf8)) as? JSON) }
    private func bucket(_ values: [String: Double]) -> EnergyBucket { EnergyBucket(start: "2030-01-01T00:00:00.000Z", end: "2030-01-01T01:00:00.000Z", coveragePct: 100, partial: false, values: values) }

    func testWattHoursChangeUnitAtExactlyOneThousandAndLoseTheDecimalsAtOneHundredThousand() {
        XCTAssertEqual(EnergyMath.format(999.4, "Wh"), "999 Wh")
        XCTAssertEqual(EnergyMath.format(1000, "Wh"), "1.00 kWh")
        XCTAssertEqual(EnergyMath.format(99_990, "Wh"), "99.99 kWh")
        XCTAssertEqual(EnergyMath.format(100_000, "Wh"), "100 kWh")
        XCTAssertEqual(EnergyMath.format(-1500, "Wh"), "-1.50 kWh")
        XCTAssertEqual(EnergyMath.format(0, "Wh"), "0 Wh")
    }

    func testAFigureThatIsNotFiniteIsADashWhateverTheUnit() {
        for unit in ["Wh", "s", "C", "n", "%", "V", "mV", "A", "Ah"] {
            XCTAssertEqual(EnergyMath.format(Double.nan, unit), "\u{2013}", unit)
            XCTAssertEqual(EnergyMath.format(Double.infinity, unit), "\u{2013}", unit)
            XCTAssertEqual(EnergyMath.format(-Double.infinity, unit), "\u{2013}", unit)
            XCTAssertEqual(EnergyMath.format(nil, unit), "\u{2013}", unit)
        }
    }

    func testSecondsAreRoundedToTheNearestMinute() {
        XCTAssertEqual(EnergyMath.format(29, "s"), "0 h 00 min")
        XCTAssertEqual(EnergyMath.format(30, "s"), "0 h 01 min")
        XCTAssertEqual(EnergyMath.format(3599, "s"), "1 h 00 min")
        XCTAssertEqual(EnergyMath.format(5400, "s"), "1 h 30 min")
    }

    func testEachOtherUnitHasItsOwnDecimals() {
        XCTAssertEqual(EnergyMath.format(21.5, "C"), "21.5 \u{00B0}C")
        XCTAssertEqual(EnergyMath.format(2, "n"), "2.00")
        XCTAssertEqual(EnergyMath.format(12.34, "%"), "12.3 %")
        XCTAssertEqual(EnergyMath.format(52.126, "V"), "52.13 V")
        XCTAssertEqual(EnergyMath.format(12.4, "mV"), "12 mV")
        XCTAssertEqual(EnergyMath.format(0, "A"), "0.0 A")
    }

    func testTheChangeAgainstTheBeforeNeedsBothFiguresAndAnythingToCompare() {
        XCTAssertEqual(EnergyMath.changePct(50, 100), -50)
        XCTAssertEqual(EnergyMath.changePct(101, 100), 1)
        XCTAssertEqual(EnergyMath.changePct(0, 100), -100)
        XCTAssertEqual(EnergyMath.changePct(1, 3), -67)
        XCTAssertEqual(EnergyMath.changePct(-50, -100), 50)
        XCTAssertNil(EnergyMath.changePct(5, nil))
        XCTAssertNil(EnergyMath.changePct(nil, nil))
        XCTAssertNil(EnergyMath.changePct(0, 0))
    }

    func testAKindThatIsNotKnownDrawsNothingAndNoPeriodsKeepTheLineInTheMiddle() {
        let unknown = EnergyMath.layout(kind: "weird", buckets: [bucket(["charge_wh": 5])], width: 100, height: 60)
        XCTAssertEqual(unknown.zero, 30, accuracy: 0.001)
        XCTAssertEqual(unknown.max, 0, accuracy: 0.001)
        XCTAssertTrue(unknown.bars.isEmpty)
        let none = EnergyMath.layout(kind: "battery", buckets: [], width: 100, height: 80)
        XCTAssertEqual(none.zero, 40, accuracy: 0.001)
        XCTAssertTrue(none.bars.isEmpty)
    }

    func testNegativeAndZeroFiguresDrawNoSegmentButTheBarKeepsItsSlot() {
        let layout = EnergyMath.layout(kind: "battery", buckets: [bucket(["discharge_wh": -5, "charge_wh": 0])], width: 100, height: 80)
        XCTAssertEqual(layout.zero, 40, accuracy: 0.001)
        XCTAssertEqual(layout.bars.count, 1)
        XCTAssertTrue(layout.bars[0].segments.isEmpty)
        XCTAssertEqual(layout.bars[0].x, 10, accuracy: 0.001)
        XCTAssertEqual(layout.bars[0].width, 80, accuracy: 0.001)
        let thin = EnergyMath.layout(kind: "battery", buckets: [bucket([:])], width: 0, height: 80)
        XCTAssertEqual(thin.bars[0].width, 1, accuracy: 0.001)
    }

    func testTheInverterStacksThreeSourcesAboveTheLineAndTwoUsesBelowIt() {
        let layout = EnergyMath.layout(kind: "inverter", buckets: [bucket(["pv_wh": 30, "grid_import_est_wh": 10, "load_wh": 20, "battery_charge_wh": 20])], width: 100, height: 80)
        XCTAssertEqual(layout.zero, 40, accuracy: 0.001)
        XCTAssertEqual(layout.max, 40, accuracy: 0.001)
        let segments = layout.bars[0].segments
        XCTAssertEqual(segments.map(\.key), ["pv_wh", "grid_import_est_wh", "load_wh", "battery_charge_wh"])
        XCTAssertEqual(segments.map(\.y), [10, 0, 40, 60])
        XCTAssertEqual(segments.map(\.height), [30, 10, 20, 20])
        XCTAssertEqual(segments[0].color, 0xFFFFB020)
        XCTAssertEqual(segments[1].color, 0xFF9B8CFF)
    }

    func testTheScaleFollowsTheBiggestSideOfEveryPeriod() {
        let layout = EnergyMath.layout(kind: "grid", buckets: [bucket(["import_wh": 100]), bucket(["export_wh": 300])], width: 200, height: 200)
        XCTAssertEqual(layout.zero, 50, accuracy: 0.001)
        XCTAssertEqual(layout.max, 300, accuracy: 0.001)
        XCTAssertEqual(layout.bars[0].segments.first?.y ?? -1, 0, accuracy: 0.001)
        XCTAssertEqual(layout.bars[0].segments.first?.height ?? -1, 50, accuracy: 0.001)
        XCTAssertEqual(layout.bars[1].segments.first?.y ?? -1, 50, accuracy: 0.001)
        XCTAssertEqual(layout.bars[1].segments.first?.height ?? -1, 150, accuracy: 0.001)
        XCTAssertEqual(layout.bars[1].x, 110, accuracy: 0.001)
    }

    func testTheStepsOfTheOtherRangesNeverGoPastTheRange() {
        func steps(_ id: String) throws -> [String] { EnergyMath.stepsFor(try XCTUnwrap(EnergyMath.ranges.first { $0.id == id })) }
        XCTAssertEqual(try steps("6h"), ["1h", "6h"])
        XCTAssertEqual(try steps("24h"), ["1h", "6h", "24h"])
        XCTAssertEqual(try steps("7d"), ["1h", "6h", "24h", "7d"])
        XCTAssertEqual(try steps("30d"), ["1h", "6h", "24h", "7d", "month"])
        XCTAssertEqual(EnergyMath.ranges.map(\.id), ["1h", "6h", "24h", "7d", "30d", "1y"])
    }

    func testEveryBarFigureIsOneOfTheFiguresOfItsKindAndEveryFigureHasWords() {
        for (kind, sides) in EnergyMath.bars {
            let known = Set((EnergyMath.fields[kind] ?? []).map { $0.key })
            XCTAssertFalse(known.isEmpty, kind)
            for entry in sides.up + sides.down { XCTAssertTrue(known.contains(entry.key), "\(kind) \(entry.key)") }
        }
        var keys: [String] = EnergyMath.extras.map { $0.key }
        for list in EnergyMath.fields.values { keys += list.map { $0.key } }
        for key in keys { XCTAssertNotEqual(EnergyMath.fieldLabel(key, t), key, key) }
        XCTAssertEqual(EnergyMath.fieldLabel("something_new", t), "something_new")
    }

    func testTheLabelsOfAnUnknownRangeStepKindOrBasisFallBackToTheLastOrNothing() {
        XCTAssertEqual(EnergyMath.rangeLabel("1y", t), "Último año")
        XCTAssertEqual(EnergyMath.rangeLabel("zzz", t), "Último año")
        XCTAssertEqual(EnergyMath.stepLabel("7d", t), "Por semana")
        XCTAssertEqual(EnergyMath.stepLabel("zzz", t), "Por mes")
        XCTAssertEqual(EnergyMath.totalLabel("grid", t), "Todos los contadores de red")
        XCTAssertEqual(EnergyMath.totalLabel("weird", t), "Todos los contadores de red")
        XCTAssertEqual(EnergyMath.basisLabel("estimated", t), "estimado")
        XCTAssertNil(EnergyMath.basisLabel("something_new", t))
        XCTAssertNil(EnergyMath.basisLabel(nil, t))
    }

    func testAChoiceIsNamedByItsDeclaredNameOrFallsBackToItsId() {
        let subjects = [EnergySubject(kind: "grid", id: "m1", name: ""), EnergySubject(kind: "grid", id: "m2", name: "Meter")]
        XCTAssertEqual(EnergyMath.choiceLabel(kind: "grid", subject: "total", subjects: subjects, topology: nil, t), "Todos los contadores de red")
        XCTAssertEqual(EnergyMath.choiceLabel(kind: "grid", subject: "@unassigned", subjects: subjects, topology: nil, t), "Inversores sin asignar")
        XCTAssertEqual(EnergyMath.choiceLabel(kind: "battery", subject: "@casa", subjects: subjects, topology: nil, t), "Grupo: casa")
        XCTAssertEqual(EnergyMath.choiceLabel(kind: "inverter", subject: "@inv", subjects: subjects, topology: nil, t), "Inversor: inv")
        XCTAssertEqual(EnergyMath.choiceLabel(kind: "grid", subject: "m1", subjects: subjects, topology: nil, t), "m1")
        XCTAssertEqual(EnergyMath.choiceLabel(kind: "grid", subject: "m2", subjects: subjects, topology: nil, t), "Meter")
        XCTAssertEqual(EnergyMath.choiceLabel(kind: "grid", subject: "gone", subjects: subjects, topology: nil, t), "gone")
        XCTAssertEqual(EnergyMath.choiceLabel(kind: "battery", subject: "m2", subjects: subjects, topology: nil, t), "m2")
    }

    func testAPeriodThatCannotBeReadKeepsItsText() {
        XCTAssertEqual(EnergyMath.periodLabel("garbage", step: "1h"), "garbage")
        XCTAssertEqual(EnergyMath.periodLabel("", step: "month"), "")
        XCTAssertEqual(EnergyMath.periodLabel("2030-06-15T12:00:00Z", step: "month"), "06/2030")
        XCTAssertEqual(EnergyMath.periodLabel("2030-06-15T12:00:00.000Z", step: "month"), "06/2030")
    }

    func testTheSubjectsOfAnAnswerWithoutListOrWithJunkInsideAreLeftOut() throws {
        XCTAssertTrue(EnergyParser.subjects(try json("{}")).isEmpty)
        XCTAssertTrue(EnergyParser.subjects(try json("{\"subjects\":\"x\"}")).isEmpty)
        let root = try json("{\"subjects\":[1,\"x\",null,{\"kind\":\"grid\",\"id\":\"m\"},{\"id\":\"no-kind\"},{\"kind\":\"battery\"}]}")
        XCTAssertEqual(EnergyParser.subjects(root), [EnergySubject(kind: "grid", id: "m", name: "")])
    }

    func testAnAnswerNeedsAKnownKindAndAListOfPeriods() throws {
        XCTAssertNil(EnergyParser.answer(try json("{\"kind\":\"grid\",\"buckets\":\"x\"}")))
        XCTAssertNil(EnergyParser.answer(try json("{\"kind\":\"grid\",\"buckets\":null}")))
        XCTAssertNil(EnergyParser.answer(try json("{\"buckets\":[]}")))
        let bare = try XCTUnwrap(EnergyParser.answer(try json("{\"kind\":\"grid\",\"buckets\":[]}")))
        XCTAssertEqual(bare.subject, "")
        XCTAssertEqual(bare.step, "")
        XCTAssertTrue(bare.basis.isEmpty)
        XCTAssertTrue(bare.series.buckets.isEmpty)
        XCTAssertEqual(bare.series.coveragePct, 0, accuracy: 0.001)
        XCTAssertFalse(bare.series.partial)
        XCTAssertNil(bare.previous)
    }

    func testAPeriodWithoutStartAndFiguresThatAreNotNumbersAreDropped() throws {
        let text = "{\"kind\":\"grid\",\"buckets\":[{\"start\":\"\",\"values\":{\"import_wh\":1}},{\"start\":\"s\",\"values\":{\"import_wh\":\"12\",\"export_wh\":5,\"estimated_s\":null}}],"
            + "\"basis\":{\"a\":\"estimated\",\"b\":3},\"previous\":{\"totals\":{}}}"
        let answer = try XCTUnwrap(EnergyParser.answer(try json(text)))
        XCTAssertEqual(answer.series.buckets.count, 1)
        XCTAssertEqual(answer.series.buckets[0].start, "s")
        XCTAssertEqual(answer.series.buckets[0].end, "")
        XCTAssertEqual(answer.series.buckets[0].coveragePct, 0, accuracy: 0.001)
        XCTAssertEqual(answer.series.buckets[0].values, ["export_wh": 5])
        XCTAssertEqual(answer.basis, ["a": "estimated"])
        XCTAssertNil(answer.previous)
    }
}
