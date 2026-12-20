// ARMOR-IOS-CONTROL - where today's widest gap came from and what was left out of it (the same cases as the Android app).
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>. GPL-3.0-or-later.
import Foundation
import XCTest
@testable import ArmorCore

final class SolarDayGapTests: XCTestCase {
    private let t = plain()

    private var day: JSON {
        ["bank": ["at": 1_893_492_000_000, "low": ["module": 1, "cell": 3, "v": 3.1] as JSON, "high": ["module": 2, "cell": 7, "v": 3.35] as JSON] as JSON,
         "discarded": [["at": 1_893_492_000_000, "module": 2, "cell": 4, "v": 9.9, "reason": "range"] as JSON,
                       ["at": 1_893_492_060_000, "module": 1, "delta_v": 0.25, "reason": "unconfirmed"] as JSON]]
    }

    func testTheWidestGapNamesBothEnds() throws {
        let line = DayGap.widestLine(try XCTUnwrap(DayGap.parse(day).widest), t)
        XCTAssertTrue(line.contains("3.100 V"))
        XCTAssertTrue(line.contains("3.350 V"))
        XCTAssertTrue(line.contains("7"))
    }

    func testEachReadingLeftOutSaysWhyAndOnlyWhatItCarries() {
        let note = DayGap.parse(day)
        XCTAssertEqual(note.leftOut.count, 2)
        XCTAssertTrue(DayGap.leftOutLine(note.leftOut[0], t).contains("9.900 V"))
        XCTAssertNil(note.leftOut[1].cell)
        XCTAssertTrue(DayGap.leftOutLine(note.leftOut[1], t).contains("250 mV"))
    }

    func testAServerThatSaysNothingGivesNothing() {
        let note = DayGap.parse(["bank_delta_v": 0.1, "bank": ["at": 1, "low": ["module": 1] as JSON] as JSON])
        XCTAssertNil(note.widest)
        XCTAssertTrue(note.leftOut.isEmpty)
    }
}
