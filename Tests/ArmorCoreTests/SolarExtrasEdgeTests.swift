// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
import XCTest
@testable import ArmorCore

/// The solar extras at their edges: the words of the dongle reader, the exact limits of the time a battery has left, the hours and minutes, and the full charges that are partly there.
final class SolarExtrasEdgeTests: XCTestCase {
    private func json(_ text: String) throws -> JSON { try XCTUnwrap(JSONSerialization.jsonObject(with: Data(text.utf8)) as? JSON) }

    private func battery(_ current: Double, _ capacity: Double?, _ full: Double?) throws -> SolarBatteryReading {
        let cap = capacity.map { "\"capacity_ah\":\($0)," } ?? ""
        let fullText = full.map { "\"full_capacity_ah\":\($0)," } ?? ""
        let text = "{\"devices\":[{\"node_id\":\"n\",\"device\":\"b\",\"kind\":\"battery\",\"reading\":{\"modules\":1,\"current_a\":\(current),\(cap)\(fullText)\"stack\":[]}}]}"
        return try XCTUnwrap(SolarParser.overview(try json(text)).devices.first?.battery)
    }

    private func status(_ state: String, reason: String = "", links: [DongleLink] = [], refused: String? = nil) -> DongleStatus {
        DongleStatus(state: state, reason: reason, listen: "0.0.0.0:8899", dongles: links, refusedAddress: refused)
    }

    private func link(_ address: String, connected: Bool) -> DongleLink {
        DongleLink(address: address, device: "d", connected: connected, ready: connected, heardSecondsAgo: nil)
    }

    func testTheReaderThatListensCountsOnlyTheConnectedDonglesAndNamesTheLastRefusedAddress() {
        let t = plain("es")
        XCTAssertEqual(SolarExtraParser.dongleText(status("listening"), t), "Escuchando \u{00B7} 0 conectados")
        let two = [link("10.0.0.5", connected: true), link("10.0.0.6", connected: false)]
        XCTAssertEqual(SolarExtraParser.dongleText(status("listening", links: two), t), "Escuchando \u{00B7} 1 conectados")
        XCTAssertEqual(SolarExtraParser.dongleText(status("listening", links: two, refused: "10.0.0.9"), t), "Escuchando \u{00B7} 1 conectados \u{00B7} última dirección rechazada: 10.0.0.9")
    }

    func testTheReaderThatDoesNotListenSaysWhyAndAnUnknownReasonIsNoData() {
        let t = plain("es")
        XCTAssertEqual(SolarExtraParser.dongleText(status("not_listening", reason: "no_file"), t), "No escucha: sin fichero de dongles")
        XCTAssertEqual(SolarExtraParser.dongleText(status("not_listening", reason: "file_not_json"), t), "No escucha: fichero de dongles rechazado")
        XCTAssertEqual(SolarExtraParser.dongleText(status("not_listening", reason: "file_refused"), t), "No escucha: fichero de dongles rechazado")
        XCTAssertEqual(SolarExtraParser.dongleText(status("not_listening", reason: "cannot_listen"), t), "No escucha: no puede abrir el puerto")
        XCTAssertEqual(SolarExtraParser.dongleText(status("not_listening", reason: "something new"), t), "No escucha: sin datos")
        XCTAssertEqual(SolarExtraParser.dongleText(status("not_listening"), t), "No escucha: sin datos")
        XCTAssertNil(SolarExtraParser.dongleText(status("off"), t))
        XCTAssertNil(SolarExtraParser.dongleText(status("anything else"), t))
    }

    func testTheWordsOfTheReaderAreGivenInTheLanguageChosen() {
        let table = ["Escuchando": "Listening", "%s conectados": "%s connected", "última dirección rechazada: %s": "last refused address: %s"]
        let t = Translator(language: "en", loader: { _ in table })
        let text = SolarExtraParser.dongleText(status("listening", links: [link("a", connected: true)], refused: "10.0.0.9"), t)
        XCTAssertEqual(text, "Listening \u{00B7} 1 connected \u{00B7} last refused address: 10.0.0.9")
    }

    func testTheDongleIsReadWithItsHeardTimeOnlyWhenTheServerGivesIt() throws {
        let root = try json(#"{"state":"not_listening","reason":"no_file","listen":"","dongles":[{"address":"a","device":"d","connected":false,"ready":false},{"address":"b","device":"e","connected":true,"ready":true,"heard_s_ago":0}],"refused":{"address":""}}"#)
        let read = try XCTUnwrap(SolarExtraParser.dongle(root))
        XCTAssertEqual(read.reason, "no_file")
        XCTAssertEqual(read.dongles.map(\.heardSecondsAgo), [nil, 0])
        XCTAssertEqual(read.dongles.map(\.connected), [false, true])
        XCTAssertNil(read.refusedAddress)
        XCTAssertNil(SolarExtraParser.dongle(try json(#"{"dongles":[]}"#)))
        let bare = try XCTUnwrap(SolarExtraParser.dongle(try json(#"{"state":"listening"}"#)))
        XCTAssertTrue(bare.dongles.isEmpty)
        XCTAssertNil(bare.refusedAddress)
    }

    func testTheTimeLeftStartsAtHalfAnAmpereAndNotBelow() throws {
        let charging = try XCTUnwrap(SolarExtraParser.timeLeft(try battery(0.5, 80, 100)))
        XCTAssertTrue(charging.toFull); XCTAssertEqual(charging.minutes, 2400)
        let discharging = try XCTUnwrap(SolarExtraParser.timeLeft(try battery(-0.5, 10, 100)))
        XCTAssertFalse(discharging.toFull); XCTAssertEqual(discharging.minutes, 1200)
        XCTAssertNil(SolarExtraParser.timeLeft(try battery(0.49, 80, 100)))
        XCTAssertNil(SolarExtraParser.timeLeft(try battery(-0.49, 80, 100)))
    }

    func testAFullBatteryAnEmptyOneAndAChargeBeyondTheFullOnesHaveNoTimeLeft() throws {
        XCTAssertNil(SolarExtraParser.timeLeft(try battery(10, 100, 100)))
        XCTAssertNil(SolarExtraParser.timeLeft(try battery(10, 120, 100)))
        XCTAssertNil(SolarExtraParser.timeLeft(try battery(-10, 0, 100)))
        XCTAssertNil(SolarExtraParser.timeLeft(try battery(-10, nil, 100)))
        let withoutFull = try XCTUnwrap(SolarExtraParser.timeLeft(try battery(-10, 5, nil)))
        XCTAssertFalse(withoutFull.toFull); XCTAssertEqual(withoutFull.minutes, 30)
    }

    func testTheTimeLeftIsRoundedToTheMinute() throws {
        let charging = try XCTUnwrap(SolarExtraParser.timeLeft(try battery(7, 80, 100)))
        XCTAssertEqual(charging.minutes, 171)
        let discharging = try XCTUnwrap(SolarExtraParser.timeLeft(try battery(-7, 10, 100)))
        XCTAssertEqual(discharging.minutes, 86)
    }

    func testTheDurationIsHoursAndTwoDigitMinutes() {
        XCTAssertEqual(SolarExtraParser.duration(0), "0 h 00 min")
        XCTAssertEqual(SolarExtraParser.duration(5), "0 h 05 min")
        XCTAssertEqual(SolarExtraParser.duration(59), "0 h 59 min")
        XCTAssertEqual(SolarExtraParser.duration(60), "1 h 00 min")
        XCTAssertEqual(SolarExtraParser.duration(605), "10 h 05 min")
    }

    func testAFullChargeWithoutMinutesTakesZeroAndABatteryWithNoGoodChargeIsLeftOut() throws {
        let text = #"{"batteries":[{"id":"n/a","charges":[{"ended_ms":0,"mean_gap_mv":5,"max_gap_mv":9}]},{"id":"n/b","charges":[{"mean_gap_mv":5,"max_gap_mv":9},{"ended_ms":1,"max_gap_mv":9}]},{"id":"n/c"}]}"#
        let all = SolarExtraParser.fullCharges(try json(text))
        XCTAssertEqual(Array(all.keys), ["n/a"])
        XCTAssertEqual(all["n/a"], [FullCharge(endedMs: 0, minutes: 0, meanGapMv: 5, maxGapMv: 9)])
    }

    func testTheExtrasStartEmptyAndKeepWhatTheyAreGiven() {
        let empty = SolarExtras()
        XCTAssertTrue(empty.silenced.isEmpty)
        XCTAssertTrue(empty.fullCharges.isEmpty)
        XCTAssertNil(empty.dongle)
        let charge = FullCharge(endedMs: 1, minutes: 2, meanGapMv: 3, maxGapMv: 4)
        let given = SolarExtras(fullCharges: ["n/a": [charge]], dongle: status("off"))
        XCTAssertEqual(given.fullCharges["n/a"], [charge])
        XCTAssertEqual(given.dongle?.state, "off")
        XCTAssertNotEqual(given, empty)
    }
}
