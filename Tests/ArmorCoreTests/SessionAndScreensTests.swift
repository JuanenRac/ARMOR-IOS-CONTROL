// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
import XCTest
@testable import ArmorCore

/// What the screens may claim: nothing that has not been read, old data said to be old, a session that follows the installation between its two addresses, and nothing lost on the way.
final class SessionAndScreensTests: XCTestCase {
    private let home = "http://192.168.0.180:8080"
    private let away = "https://casa.example.org"
    private let moment = TimeText.date("2026-03-04T10:00:00Z")!

    /// A server whose answers can fail one by one.
    private final class Partial: FakeApi, @unchecked Sendable {
        var statusFails = false
        var factsFail = false
        var alarmsFail = false
        var active: [Alarm] = []
        override func status(_ origin: String) async throws -> ArmorSnapshot {
            if statusFails { throw ArmorApiError(message: "boom", status: 500) }
            return try await super.status(origin)
        }
        override func sessionFacts(_ origin: String) async throws -> SessionFacts {
            if factsFail { throw ArmorApiError(message: "boom", status: 500) }
            return try await super.sessionFacts(origin)
        }
        override func alarms(_ origin: String) async throws -> (active: [Alarm], recent: [Alarm]) {
            if alarmsFail { throw ArmorApiError(message: "boom", status: 500) }
            return (active, [])
        }
    }

    private func alarm(_ id: String, acknowledgedBy: String? = nil) -> Alarm {
        Alarm(id: id, sourceType: "device", sourceId: "d1", severity: "critical", code: "smoke", raisedAt: "2026-03-04T09:00:00Z", acknowledgedBy: acknowledgedBy, cleared: false, detail: [], falseAlarm: nil)
    }

    private func raised(_ id: Int, at: String) -> ArmorEvent {
        ArmorEvent(id: id, at: at, type: "alarm", subject: "d1", from: nil, to: "raised", targets: nil, mode: nil, severity: "critical", code: "smoke", sourceType: "device")
    }

    func testAStatusThatDidNotComeIsNeitherArmedNorDisarmedAndTheRestIsStillShown() async throws {
        let api = Partial()
        api.statusFails = true
        api.active = [alarm("a1")]
        let (controller, _, _, _, _) = makeController(api: api)
        _ = try await controller.signIn(origin: home, username: "ana", password: "pw", remember: false)
        _ = await controller.refresh()
        XCTAssertFalse(controller.state.statusKnown)
        XCTAssertTrue(controller.state.alarmsKnown)
        XCTAssertEqual(controller.state.active.count, 1)
        XCTAssertTrue(controller.state.lastRefreshFailed)
        api.statusFails = false
        api.alarmsFail = true
        _ = await controller.refresh()
        XCTAssertTrue(controller.state.statusKnown)
        XCTAssertEqual(controller.state.active.count, 1, "the alarms read before stay while the list does not answer")
    }

    func testNoOrderGoesOutWhileThePermissionsAreUnknown() async throws {
        let api = Partial()
        api.factsFail = true
        let (controller, _, _, _, _) = makeController(api: api)
        _ = try await controller.signIn(origin: home, username: "ana", password: "pw", remember: false)
        XCTAssertFalse(controller.state.factsKnown)
        do { try await controller.arm(); XCTFail("an order went out") } catch { XCTAssertEqual(error as? ControllerError, .factsUnknown) }
        api.factsFail = false
        _ = await controller.refresh()
        XCTAssertTrue(controller.state.factsKnown)
        try await controller.arm()
        XCTAssertTrue(api.calls.contains("mode:armed:-"))
    }

    func testTheSessionGoesToTheOtherAddressOfTheInstallationOnlyOverHttps() async throws {
        let (controller, api, _, _, vault) = makeController()
        _ = try await controller.signIn(origin: home, username: "ana", password: "pw", remember: false)
        let moved = await controller.move(to: away, sameServer: true)
        XCTAssertTrue(moved)
        XCTAssertEqual(controller.state.origin, away)
        XCTAssertNotNil(vault.loadSession(origin: away))
        XCTAssertTrue(api.calls.contains("restore"))
    }

    func testAnotherServerNeverReceivesTheSessionOfThisOne() async throws {
        let (controller, api, _, _, _) = makeController()
        _ = try await controller.signIn(origin: home, username: "ana", password: "pw", remember: false)
        let moved = await controller.move(to: "https://otra.example.org", sameServer: false)
        XCTAssertFalse(moved)
        XCTAssertFalse(api.calls.contains("restore"))
        controller.leave()
        XCTAssertFalse(controller.state.signedIn)
        XCTAssertNil(controller.state.origin)
    }

    func testGivingUpClosesEverySessionKeptAndForgetsIt() async throws {
        let (controller, api, _, _, vault) = makeController()
        _ = try await controller.signIn(origin: home, username: "ana", password: "pw", remember: true)
        await controller.abandonAll()
        XCTAssertTrue(api.calls.contains("close"))
        XCTAssertNil(vault.loadSession(origin: home))
        XCTAssertFalse(controller.state.signedIn)
    }

    func testAnOldAlarmIsStillNewsOnlyWhileItGoesOnAndOnlyOnce() {
        let events = [raised(1, at: "2026-03-04T08:00:00Z"), raised(2, at: "2026-03-04T08:30:00Z")]
        XCTAssertEqual(AlarmPolicy.stillNews(events, active: [alarm("a1")], now: moment).map(\.id), [2])
        XCTAssertEqual(AlarmPolicy.stillNews(events, active: [alarm("a1", acknowledgedBy: "ana")], now: moment).map(\.id), [])
        XCTAssertEqual(AlarmPolicy.stillNews(events, active: [], now: moment).map(\.id), [])
        XCTAssertEqual(AlarmPolicy.stillNews(events, active: nil, now: moment).map(\.id), [1, 2], "an unread list loses nothing")
    }

    func testALateNoticeCarriesItsTime() {
        let events = [raised(1, at: "2026-03-04T08:00:00Z")]
        let notice = AlarmNotice(id: 1, title: "t", text: "humo", severity: "critical")
        let stamped = AlarmPolicy.withTimes([notice], of: events, now: moment, timeZone: TimeZone(identifier: "UTC")!)
        XCTAssertEqual(stamped.first?.text, "humo · 08:00")
    }

    func testTimesAreShownInTheZoneOfThePhone() {
        let utc = TimeZone(identifier: "UTC")!
        XCTAssertEqual(TimeText.full("2026-03-05T10:42:17.123Z", timeZone: utc), "05/03/2026 10:42")
        XCTAssertEqual(TimeText.full("not a time", timeZone: utc), "not a time")
        XCTAssertEqual(TimeText.short("2026-03-03T23:10:00Z", now: moment, timeZone: utc), "03/03 23:10")
    }

    func testASilentServerIsSaidAfterTwoLostAnswers() {
        var status = ReadStatus()
        status.succeeded(at: moment)
        status.failed()
        XCTAssertNil(status.notice(plain(), now: moment))
        status.failed()
        XCTAssertTrue(status.notice(plain(), now: moment)?.hasPrefix("Servidor sin respuesta: datos de las ") == true)
        status.succeeded(at: moment)
        XCTAssertNil(status.notice(plain(), now: moment))
    }

    func testAHugeOrBrokenNumberDoesNotStopTheApp() {
        XCTAssertEqual(Int.clamping(.infinity), 0)
        XCTAssertEqual(Int.clamping(.nan), 0)
        XCTAssertEqual(Int.clamping(1e300), 9_000_000_000_000_000)
    }

    func testChoosingAnAddressOfTheInstallationKeepsBoth() {
        let both = SavedInstallation(homeHost: "192.168.0.50", homePort: "8080", awayHost: "https://casa.example.org", awayPort: "443")
        XCTAssertEqual(ServerChoice.installation(for: "http://192.168.0.50:8080", current: both), both)
        XCTAssertEqual(ServerChoice.installation(for: "https://casa.example.org:443", current: both), both)
        XCTAssertEqual(ServerChoice.installation(for: "https://otra.example.org", current: both)?.awayHost, "")
    }

    func testAKeychainThatRefusesIsNotReportedAsDone() {
        let secrets = MemorySecrets()
        let vault = SessionVault(secrets: secrets, prefs: MemoryStore())
        vault.saveSession(SessionCookie(name: "n", value: "v"), origin: home)
        secrets.failsToWrite = true
        XCTAssertFalse(vault.setTiedToUnlock(true))
        XCTAssertEqual(vault.loadSession(origin: home)?.value, "v", "the earlier value is kept")
    }

    func testAMessageForTheWatchWaitsOnlyWhileItIsAlive() {
        var time: Int64 = 1000
        let outbox = WatchOutbox(now: { time })
        outbox.keep(#"{"type":"alert","ttlSeconds":60,"alertId":"a"}"#)
        outbox.keep(#"{"type":"relay","enabled":true}"#)
        outbox.keep(#"{"type":"alert","ttlSeconds":10,"alertId":"b"}"#)
        time = 1030
        XCTAssertEqual(outbox.drain().count, 1)
        XCTAssertTrue(outbox.drain().isEmpty)
    }

    func testAPushOfAnAlarmCarriesItsButtonsAndUrgency() {
        let push = NoticeActions.push(["type": "alarm", "alarm_id": "a-1", "severity": "critical", "source_type": "device"])
        XCTAssertEqual(push?.info[NoticeActions.alarmKey], "a-1")
        XCTAssertEqual(push?.category, NoticeActions.categoryId)
        XCTAssertEqual(push?.critical, true)
        XCTAssertNil(NoticeActions.push(["aps": "x"]))
    }
}
