// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
import XCTest
@testable import ArmorCore

/// Faults of everyday use: a notice that arrives while an order goes out, a second server that numbers its history on its own, a session the server renews, a pasted port and a long title.
final class CoreFaultsTests: XCTestCase {
    private let origin = "http://192.168.0.180:8080"

    private func event(_ id: Int, at: String = "2026-03-04T10:00:00Z") -> ArmorEvent {
        ArmorEvent(id: id, at: at, type: "alarm", subject: "d1", from: nil, to: "raised", targets: nil, mode: nil, severity: "critical", code: "smoke", sourceType: "device")
    }

    func testANoticeThatArrivesWhileAnOrderGoesOutIsStillHandedOver() async throws {
        let (controller, api, _, _, _) = makeController()
        _ = try await controller.signIn(origin: origin, username: "ana", password: "pw", remember: false)
        api.historyEvents = [event(1)]
        _ = await controller.refresh()
        api.historyEvents = [event(1), event(2)]
        try await controller.arm()
        let notices = await controller.refresh()
        XCTAssertEqual(notices.map(\.id), [2])
        let again = await controller.refresh()
        XCTAssertTrue(again.isEmpty)
    }

    func testAServerWithItsOwnNumbersIsNotSilenced() {
        let seen = SeenEvents()
        _ = seen.fresh([event(500)])
        XCTAssertTrue(seen.fresh([event(3)]).isEmpty, "the first reading of the other server only records")
        XCTAssertEqual(seen.fresh([event(3), event(4)]).map(\.id), [4])
        XCTAssertTrue(seen.fresh([event(4, at: "2026-03-05T09:00:00Z"), event(9, at: "2026-03-05T09:00:00Z")]).isEmpty, "another event under the same number is another server")
    }

    func testOldHistoryOfAnotherServerIsNotAnnouncedAndSigningOutStartsAgain() {
        let seen = SeenEvents()
        _ = seen.fresh([event(20, at: "2026-03-04T10:00:00Z")])
        XCTAssertTrue(seen.fresh([event(451, at: "2026-01-02T10:00:00Z")]).isEmpty)
        seen.reset()
        XCTAssertTrue(seen.fresh([event(7)]).isEmpty)
        XCTAssertEqual(seen.fresh([event(7), event(8)]).map(\.id), [8])
    }

    func testASessionRenewedDuringAReadingIsKept() async throws {
        let (controller, api, _, _, vault) = makeController()
        _ = try await controller.signIn(origin: origin, username: "ana", password: "pw", remember: false)
        api.jar = SessionCookie(name: "armor_studio_sid", value: "rotated")
        _ = await controller.refresh()
        XCTAssertEqual(vault.loadSession(origin: origin)?.value, "rotated")
    }

    func testAPortPastedWithTheAddressIsTheOneUsed() {
        XCTAssertEqual(ServerEndpoint.fromHostAndPort("192.168.0.10:9443", "8080")?.origin, "http://192.168.0.10:9443")
        XCTAssertEqual(ServerEndpoint.fromHostAndPort("https://casa.duckdns.org:9443/", "443")?.origin, "https://casa.duckdns.org:9443")
        XCTAssertNil(ServerEndpoint.fromHostAndPort("192.168.0.10:abc", "8080"))
    }

    func testALongTitleWithEmojisFitsTheWatch() {
        let clipped = WatchRelay.clipped(String(repeating: "\u{1F514}", count: 40), 60)
        XCTAssertEqual(clipped.utf16.count, 60)
        XCTAssertEqual(clipped.count, 30)
        XCTAssertEqual(WatchRelay.clipped("abc", 60), "abc")
    }

    func testTheLockClockRunsOn() {
        let before = LockPolicy.millisecondsSinceBoot()
        XCTAssertGreaterThan(before, 0)
        XCTAssertGreaterThanOrEqual(LockPolicy.millisecondsSinceBoot(), before)
    }
}
