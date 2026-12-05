import XCTest
@testable import ArmorCore

/// Where the house is fed from and the panel fields, as derived from an inverter reading.
final class SolarSupplyTests: XCTestCase {
    private func reading(_ over: [String: Any] = [:], remove: [String] = []) throws -> SolarInverterReading {
        var r: [String: Any] = ["mode": "line", "grid_v": 231, "grid_hz": 50, "out_v": 230, "out_hz": 50, "load_on": true, "pv_v": 150, "pv_a": 4, "pv_w": 600, "battery_a": 2]
        over.forEach { r[$0.key] = $0.value }
        remove.forEach { r[$0] = nil }
        let device: [String: Any] = ["node_id": "a", "device": "b", "kind": "inverter", "reading": r]
        let data = try JSONSerialization.data(withJSONObject: device)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? JSON)
        return try XCTUnwrap(SolarParser.device(json)?.inverter)
    }

    func testEveryRuleOfTheSupplyInOrder() throws {
        let cases: [([String: Any], HouseSupply)] = [
            ([:], .grid), (["mode": "fault"], .unknown), (["mode": "unknown"], .unknown), (["mode": "standby"], .off), (["mode": "power_on"], .off),
            (["load_on": false], .off), (["grid_v": 0, "grid_hz": 0, "out_v": 0, "out_hz": 0], .unknown), (["mode": "battery", "out_v": 12], .off),
            (["mode": "battery"], .solar), (["mode": "battery", "battery_a": -8], .solarBattery), (["mode": "power_saving", "pv_w": 0, "battery_a": -8], .battery),
        ]
        for (over, wanted) in cases { XCTAssertEqual(SolarSupply.house(try reading(over), stale: false), wanted, "\(over)") }
        XCTAssertEqual(SolarSupply.house(try reading(), stale: true), .unknown)
    }

    func testTheSecondFieldIsTakenOutOfTheTotalAndOnlyExistsWhenTold() throws {
        XCTAssertEqual(SolarSupply.pvFields(try reading()), [PvField(field: 1, volts: 150, amps: 4, watts: 600)])
        XCTAssertEqual(SolarSupply.pvFields(try reading(["pv2_v": 130, "pv2_a": 1.5, "pv2_w": 200])), [PvField(field: 1, volts: 150, amps: 4, watts: 400), PvField(field: 2, volts: 130, amps: 1.5, watts: 200)])
        XCTAssertEqual(SolarSupply.pvFields(try reading(["pv_w": 100, "pv2_v": 130, "pv2_w": 200])).first?.watts, 0)
        XCTAssertEqual(try reading(["ratings": ["output_priority": "sbu"]]).outputPriority, "sbu")
        // the mode walks through what the inverter reports; without it, or with a new word, the common one stays
        for mode in ["bypass", "charging", "hybrid", "eco", "battery_test"] { XCTAssertEqual(SolarSupply.shownMode(try reading(["reported_mode": mode])), mode) }
        XCTAssertEqual(SolarSupply.shownMode(try reading()), "line")
        XCTAssertEqual(SolarSupply.shownMode(try reading(["reported_mode": "something_new"])), "line")
        // the output current: the unit's own, else apparent power over voltage, else not told
        XCTAssertEqual(SolarSupply.outputAmps(try reading(["out_a": 3.2, "out_va": 900]))?.amps, 3.2)
        XCTAssertEqual(SolarSupply.outputAmps(try reading(["out_va": 1150]))?.approximate, true)
        XCTAssertEqual(SolarSupply.outputAmps(try reading(["out_va": 1150]))?.amps, 5)
        XCTAssertNil(SolarSupply.outputAmps(try reading()))
        XCTAssertNil(SolarSupply.outputAmps(try reading(["out_va": 0, "out_w": 300])))
        XCTAssertNil(SolarSupply.outputAmps(try reading(["out_v": 12, "out_va": 100])))
        XCTAssertEqual(SolarSupply.outputText(try reading(["grid_v": 0, "grid_hz": 0, "out_v": 0, "out_hz": 0, "out_a": 1])), "—")
    }
}

/// The very short view of the watch: a message of the contract, only of what is being read now.
final class WatchSolarMessageTests: XCTestCase {
    private func overview(_ extra: String) throws -> SolarOverview {
        let text = "{\"devices\":[{\"node_id\":\"a\",\"device\":\"b\",\"kind\":\"inverter\",\(extra)\"reading\":{\"mode\":\"line\",\"grid_v\":230,\"load_on\":true,\"pv_w\":900}}],\"waiting\":[]}"
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(text.utf8)) as? JSON)
        return SolarParser.overview(json)
    }

    func testTheViewOfOneInverterFitsTheLimitsAndAnExampleIsNotSent() throws {
        let message = try XCTUnwrap(WatchRelay.solarMessage(try overview(""), { $0 }))
        XCTAssertTrue(message.contains("\"type\":\"solar\""))
        XCTAssertNil(WatchRelay.solarMessage(try overview("\"example\":true,"), { $0 }))
        XCTAssertNil(WatchRelay.solarMessage(try overview("\"stale\":true,"), { $0 }))
        // the read away from the Solar screen: at once the first time, then only when half of the life of the view has gone
        XCTAssertTrue(WatchRelay.solarDue(last: nil, now: 0))
        XCTAssertFalse(WatchRelay.solarDue(last: 10, now: 10 + WatchRelay.solarEverySeconds - 1))
        XCTAssertTrue(WatchRelay.solarDue(last: 10, now: 10 + WatchRelay.solarEverySeconds))
    }
}
