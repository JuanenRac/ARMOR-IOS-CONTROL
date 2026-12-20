// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
import XCTest
@testable import ArmorCore

/// The full charges, the dongle reader and the time a battery has left, read as the contract of ARMOR-COMMON describes them.
final class SolarExtrasTests: XCTestCase {
    private func json(_ text: String) throws -> JSON { try XCTUnwrap(JSONSerialization.jsonObject(with: Data(text.utf8)) as? JSON) }

    private func battery(_ current: Double, _ capacity: Double?, _ full: Double?) throws -> SolarBatteryReading {
        let cap = capacity.map { "\"capacity_ah\":\($0)," } ?? ""
        let fullText = full.map { "\"full_capacity_ah\":\($0)," } ?? ""
        let text = "{\"devices\":[{\"node_id\":\"n\",\"device\":\"b\",\"kind\":\"battery\",\"reading\":{\"modules\":1,\"current_a\":\(current),\(cap)\(fullText)\"stack\":[]}}]}"
        return try XCTUnwrap(SolarParser.overview(try json(text)).devices.first?.battery)
    }

    func testTheLastFullChargesOfEachBatteryAreKeptOldestFirstAndABrokenOneIsLeftOut() throws {
        let root = try json("{\"batteries\":[{\"id\":\"n/b\",\"charges\":[{\"ended_ms\":1000,\"minutes\":10,\"mean_gap_mv\":12,\"max_gap_mv\":30},{\"ended_ms\":2000},{\"ended_ms\":3000,\"minutes\":10,\"mean_gap_mv\":15,\"max_gap_mv\":40}]},{\"id\":\"\",\"charges\":[]}]}")
        let all = SolarExtraParser.fullCharges(root)
        XCTAssertEqual(all["n/b"]?.map(\.meanGapMv), [12, 15])
        XCTAssertEqual(all.count, 1)
        XCTAssertTrue(SolarExtraParser.fullCharges([:]).isEmpty)
    }

    func testTheReaderOfTheDongleIsReadAndAnUnknownStateIsNothing() throws {
        let listening = try XCTUnwrap(SolarExtraParser.dongle(try json("{\"state\":\"listening\",\"reason\":\"\",\"listen\":\"0.0.0.0:8899\",\"dongles\":[{\"address\":\"10.0.0.5\",\"device\":\"d\",\"connected\":true,\"ready\":true,\"heard_s_ago\":3}],\"refused\":{\"address\":\"10.0.0.9\",\"seconds_ago\":5}}")))
        XCTAssertEqual(listening.state, "listening")
        XCTAssertEqual(listening.dongles.filter(\.connected).count, 1)
        XCTAssertEqual(listening.refusedAddress, "10.0.0.9")
        XCTAssertNil(SolarExtraParser.dongle(try json("{\"state\":\"weird\"}")))
        let off = try XCTUnwrap(SolarExtraParser.dongle(try json("{\"state\":\"off\",\"reason\":\"\",\"dongles\":[]}")))
        XCTAssertNil(SolarExtraParser.dongleText(off, Translator()))
    }

    func testTheTimeLeftIsToFullWhileChargingToEmptyWhileDischargingAndNothingAtRestOrWithoutCharge() throws {
        let charging = try XCTUnwrap(SolarExtraParser.timeLeft(try battery(10, 80, 100)))
        XCTAssertTrue(charging.toFull); XCTAssertEqual(charging.minutes, 120)
        let discharging = try XCTUnwrap(SolarExtraParser.timeLeft(try battery(-20, 20, 100)))
        XCTAssertFalse(discharging.toFull); XCTAssertEqual(discharging.minutes, 60)
        XCTAssertNil(SolarExtraParser.timeLeft(try battery(0.2, 80, 100)))
        XCTAssertNil(SolarExtraParser.timeLeft(try battery(5, nil, 100)))
        XCTAssertNil(SolarExtraParser.timeLeft(try battery(5, 80, nil)))
        XCTAssertEqual(SolarExtraParser.duration(125), "2 h 05 min")
    }
}
