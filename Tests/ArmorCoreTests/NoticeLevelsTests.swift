// ARMOR-IOS-CONTROL - the notice levels on the phone.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>. GPL-3.0-or-later.
import XCTest
@testable import ArmorCore

final class NoticeLevelsTests: XCTestCase {
    private func alarm(_ json: String) throws -> ArmorEvent {
        try XCTUnwrap(ArmorEvent.parse(try Json.object(Data(json.utf8))))
    }

    private func told(_ level: Int, _ min: Int?, held: String? = nil, severity: String = "warning", code: String = "network_port_opened") throws -> Int {
        let extra = held.map { ",\"held\":\"\($0)\",\"quiet\":\"silenced\"" } ?? ""
        let event = try alarm("{\"id\":1,\"at\":\"\",\"type\":\"alarm\",\"source\":\"network:a\",\"state\":\"raised\",\"severity\":\"\(severity)\",\"code\":\"\(code)\",\"source_type\":\"network\",\"level\":\(level)\(extra)}")
        return AlarmPolicy.notices([event], armed: true, Translator(language: "es"), minLevel: min).count
    }

    func testTheMinimumOfThePersonAndWhatAlwaysArrives() throws {
        XCTAssertEqual(try told(3, 5), 0)
        XCTAssertEqual(try told(6, 5), 1)
        XCTAssertEqual(try told(6, 8), 0)
        XCTAssertEqual(try told(6, 10, severity: "critical"), 1)
        XCTAssertEqual(try told(2, 10, severity: "high", code: "panic"), 1)
    }

    func testWhatTheServerHeld() throws {
        XCTAssertEqual(try told(3, 2, held: "level"), 1)
        XCTAssertEqual(try told(3, nil, held: "level"), 0)
        XCTAssertEqual(try told(9, 1, held: "muted"), 0)
        XCTAssertEqual(try told(9, 1, held: "grouped"), 0)
    }

    func testASummaryIsOneNoticeWithItsCounts() throws {
        let event = try alarm(#"{"id":2,"at":"","type":"alarm","source":"network:a","state":"raised","severity":"warning","code":"network_port_opened","source_type":"network","level":6,"count":8,"devices":5}"#)
        let notices = AlarmPolicy.notices([event], armed: true, Translator(language: "es"), minLevel: 5)
        XCTAssertEqual(notices.count, 1)
        XCTAssertTrue(notices[0].text.contains("8") && notices[0].text.contains("5"), notices[0].text)
    }

    func testTheAnswerOfTheServer() throws {
        XCTAssertEqual(NoticeLevels.parse(try Json.object(Data(#"{"min_level":null,"server_min_level":5,"effective_min_level":5}"#.utf8))), NoticeLevels(own: nil, server: 5, effective: 5))
        XCTAssertNil(NoticeLevels.parse(try Json.object(Data("{}".utf8))))
    }
}
