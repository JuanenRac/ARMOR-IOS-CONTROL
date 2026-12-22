// ARMOR-IOS-CONTROL - the exact limits of the notice levels, the lines of the history, the memory of the events already told and the answers of an older server.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>. GPL-3.0-or-later.
import Foundation
import XCTest
@testable import ArmorCore

final class AlarmPolicyEdgeTests: XCTestCase {
    private let t = plain()

    private func ev(_ id: Int, _ type: String = "alarm", subject: String = "n1", from: String? = nil, to: String? = nil, targets: Int? = nil, severity: String? = nil, code: String? = nil,
                    source: String? = nil, field: String? = nil, alarmId: String? = nil, quiet: String? = nil, level: Int? = nil, held: String? = nil, count: Int? = nil, devices: Int? = nil) -> ArmorEvent {
        ArmorEvent(id: id, at: "", type: type, subject: subject, from: from, to: to, targets: targets, mode: nil, severity: severity, code: code, sourceType: source, field: field,
                   alarmId: alarmId, quiet: quiet, level: level, held: held, count: count, devices: devices)
    }

    private func raised(_ id: Int, source: String? = "device", severity: String? = nil, level: Int? = nil, code: String? = "something_new", held: String? = nil, quiet: String? = nil, count: Int? = nil, devices: Int? = nil) -> ArmorEvent {
        ev(id, "alarm", to: "raised", severity: severity, code: code, source: source, quiet: quiet, level: level, held: held, count: count, devices: devices)
    }

    func testAnEventAtExactlyTheMinimumIsToldAndOneBelowIsNot() {
        XCTAssertFalse(AlarmPolicy.leftOut(raised(1, level: 3), minLevel: 3))
        XCTAssertTrue(AlarmPolicy.leftOut(raised(1, level: 2), minLevel: 3))
        XCTAssertFalse(AlarmPolicy.leftOut(raised(1, level: nil), minLevel: 5))
        XCTAssertFalse(AlarmPolicy.leftOut(raised(1, level: 1), minLevel: nil))
    }

    func testACriticalAlarmAndThePanicButtonAreToldWhateverTheMinimum() {
        XCTAssertFalse(AlarmPolicy.leftOut(raised(1, severity: "critical", level: 1), minLevel: 10))
        XCTAssertFalse(AlarmPolicy.leftOut(raised(1, severity: "high", level: 1, code: "panic"), minLevel: 10))
        XCTAssertTrue(AlarmPolicy.leftOut(raised(1, severity: "high", level: 1), minLevel: 10))
    }

    func testMutedAndGroupedEventsAreLeftOutEvenWhenCritical() {
        XCTAssertTrue(AlarmPolicy.leftOut(raised(1, severity: "critical", held: "muted"), minLevel: nil))
        XCTAssertTrue(AlarmPolicy.leftOut(raised(1, severity: "critical", held: "grouped"), minLevel: 1))
        XCTAssertFalse(AlarmPolicy.leftOut(raised(1, held: "something_new"), minLevel: nil))
    }

    func testAnEventHeldOnlyForItsLevelIsToldWhenThePersonAskedForALowerOne() {
        XCTAssertFalse(AlarmPolicy.leftOut(raised(1, level: 5, held: "level", quiet: "known"), minLevel: 3))
        XCTAssertTrue(AlarmPolicy.leftOut(raised(1, level: 5, held: "level", quiet: "known"), minLevel: nil))
        XCTAssertFalse(AlarmPolicy.leftOut(raised(1, level: 5, held: "level"), minLevel: nil))
        XCTAssertTrue(AlarmPolicy.leftOut(raised(1, level: 1, held: "level"), minLevel: 5))
    }

    func testADiscreetBatteryNoticeIsLeftOutUnlessItIsAFaultOfTheElectronics() {
        XCTAssertTrue(AlarmPolicy.leftOut(raised(1, code: "solar_battery_alarm", quiet: "known"), minLevel: nil))
        XCTAssertFalse(AlarmPolicy.leftOut(raised(1, code: "solar_battery_fault", quiet: "known"), minLevel: nil))
        XCTAssertTrue(AlarmPolicy.leftOut(raised(1, level: 1, code: "solar_battery_fault", quiet: "known"), minLevel: 5))
        XCTAssertFalse(AlarmPolicy.isSilent(nil))
        XCTAssertTrue(AlarmPolicy.isSilent("duress_disarm"))
        XCTAssertFalse(AlarmPolicy.isElectronicsFault(nil))
    }

    func testTheNoticesComeOldestFirstAndTheLevelFiltersThem() {
        let events = [raised(5, severity: "high", level: 4), raised(2, severity: "high", level: 2), raised(9, severity: "critical", level: 1)]
        XCTAssertEqual(AlarmPolicy.notices(events, armed: true, t).map(\.id), [2, 5, 9])
        XCTAssertEqual(AlarmPolicy.notices(events, armed: true, t, minLevel: 3).map(\.id), [5, 9])
        XCTAssertTrue(AlarmPolicy.notices([], armed: true, t).isEmpty)
    }

    func testAnAlarmNoticeCarriesWhereItCameFromTheAlarmItNamesAndItsCode() throws {
        let notice = try XCTUnwrap(AlarmPolicy.notices([ev(1, "alarm", to: "raised", severity: "high", code: "something_new", source: "solar", alarmId: "a9")], armed: false, t).first)
        XCTAssertEqual(notice.title, "ALARMA ALTA")
        XCTAssertEqual(notice.text, "something_new · n1")
        XCTAssertEqual(notice.severity, "high")
        XCTAssertEqual(notice.kind, "alarm.solar")
        XCTAssertEqual(notice.alarmId, "a9")
        XCTAssertEqual(notice.code, "something_new")
        XCTAssertNil(notice.cameraId)
    }

    func testAnAlarmWithoutSeverityIsAWarningAndAGroupIsOneSummary() throws {
        let one = try XCTUnwrap(AlarmPolicy.notices([raised(1)], armed: true, t).first)
        XCTAssertEqual(one.severity, "warning")
        XCTAssertEqual(one.title, "ALARMA AVISO")
        let many = try XCTUnwrap(AlarmPolicy.notices([raised(2, count: 4, devices: 2)], armed: true, t).first)
        XCTAssertEqual(many.text, "4 avisos de 2 equipos: something_new")
        let noPlaces = try XCTUnwrap(AlarmPolicy.notices([raised(3, count: 2)], armed: true, t).first)
        XCTAssertEqual(noPlaces.text, "2 avisos de 1 equipos: something_new")
        let single = try XCTUnwrap(AlarmPolicy.notices([raised(4, count: 1)], armed: true, t).first)
        XCTAssertEqual(single.text, "something_new · n1")
    }

    func testOnlyARaisedAlarmOfAKnownSourceWakesThePerson() {
        XCTAssertTrue(AlarmPolicy.notices([raised(1, source: nil)], armed: true, t).isEmpty)
        XCTAssertTrue(AlarmPolicy.notices([raised(1, source: "camera")], armed: true, t).isEmpty)
        XCTAssertTrue(AlarmPolicy.notices([ev(1, "alarm", to: "cleared", code: "something_new", source: "device")], armed: true, t).isEmpty)
        XCTAssertTrue(AlarmPolicy.notices([ev(1, "mode", to: "armed")], armed: true, t).isEmpty)
        XCTAssertTrue(AlarmPolicy.notices([ev(1, "alert", to: "review")], armed: true, t).isEmpty)
        XCTAssertTrue(AlarmPolicy.notices([ev(1, "node", to: "online")], armed: true, t).isEmpty)
        for source in ["device", "solar", "electrical", "network", "alarm"] { XCTAssertEqual(AlarmPolicy.notices([raised(1, source: source)], armed: false, t).count, 1, source) }
    }

    func testAnAlertAtHighNamesTheTargetsAndZeroWhenTheServerGaveNone() throws {
        let alert = try XCTUnwrap(AlarmPolicy.notices([ev(1, "alert", to: "high")], armed: false, t).first)
        XCTAssertEqual(alert.title, "ALERTA ALTA")
        XCTAssertEqual(alert.text, "n1: 0 objetivos")
        XCTAssertEqual(alert.kind, "alert")
        XCTAssertEqual(try XCTUnwrap(AlarmPolicy.notices([ev(2, "alert", to: "high", targets: 3)], armed: false, t).first).text, "n1: 3 objetivos")
    }

    func testACameraThatStoppedAnsweringCarriesItsIdOnlyWhenItIsAValidOne() throws {
        func cameraId(_ subject: String) throws -> String? { try XCTUnwrap(AlarmPolicy.notices([ev(1, "camera", subject: subject, to: "offline")], armed: false, t).first).cameraId }
        XCTAssertEqual(try cameraId("cam-1.a_B"), "cam-1.a_B")
        XCTAssertNil(try cameraId("cam 1"))
        XCTAssertNil(try cameraId("../x"))
        XCTAssertNil(try cameraId(String(repeating: "a", count: 81)))
        XCTAssertEqual(try cameraId(String(repeating: "a", count: 80)), String(repeating: "a", count: 80))
    }

    func testTheHistoryLineOfAnAlertAndOfACameraUsesTheWordsOfTheStates() {
        XCTAssertEqual(AlarmPolicy.describe(ev(1, "alert", from: "normal", to: "high", targets: 2), t), "n1: normal → ALTA (2 objetivos)")
        XCTAssertEqual(AlarmPolicy.describe(ev(1, "alert", from: "high", to: "review"), t), "n1: ALTA → revisar (0 objetivos)")
        XCTAssertEqual(AlarmPolicy.describe(ev(1, "alert", from: "x", to: "y", targets: 1), t), "n1: x → y (1 objetivos)")
        XCTAssertEqual(AlarmPolicy.describe(ev(1, "camera", subject: "cam1", from: "online", to: "offline"), t), "cam1: en línea → fuera de línea")
        XCTAssertEqual(AlarmPolicy.describe(ev(1, "camera", subject: "cam1", from: "stale", to: "unknown"), t), "cam1: en silencio → desconocido")
        XCTAssertEqual(AlarmPolicy.describe(ev(1, "camera", subject: "cam1", from: "online", to: "something_new"), t), "cam1: en línea → something_new")
    }

    func testTheHistoryLineOfAnAlarmNamesItsStateOrTheSummaryOfARepeat() {
        XCTAssertEqual(AlarmPolicy.describe(ev(1, "alarm", to: "raised", code: "something_new"), t), "something_new · n1 · generada")
        XCTAssertEqual(AlarmPolicy.describe(ev(1, "alarm", to: "acknowledged", code: "something_new"), t), "something_new · n1 · confirmada")
        XCTAssertEqual(AlarmPolicy.describe(ev(1, "alarm", to: "cleared", code: "something_new"), t), "something_new · n1 · cerrada")
        XCTAssertEqual(AlarmPolicy.describe(ev(1, "alarm", to: "something_new", code: "something_new"), t), "something_new · n1 · something_new")
        XCTAssertEqual(AlarmPolicy.describe(ev(1, "alarm", to: "raised", code: "something_new", count: 4, devices: 2), t), "4 avisos de 2 equipos: something_new")
        XCTAssertEqual(AlarmPolicy.describe(ev(1, "alarm", to: "raised", code: "something_new", count: 1), t), "something_new · n1 · generada")
    }

    func testTheHistoryLineOfADeviceNamesTheFieldAndTheChange() {
        XCTAssertEqual(AlarmPolicy.describe(ev(1, "device", to: "true", field: "open"), t), "n1: abierto sí")
        XCTAssertEqual(AlarmPolicy.describe(ev(1, "device", from: "false", to: "true", field: "open"), t), "n1: abierto no → sí")
        XCTAssertEqual(AlarmPolicy.describe(ev(1, "device", to: "true", field: "tamper"), t), "n1: manipulación sí")
        XCTAssertEqual(AlarmPolicy.describe(ev(1, "device", to: "false", field: "online"), t), "n1: conexión no")
        XCTAssertEqual(AlarmPolicy.describe(ev(1, "device", to: "true", field: "locked"), t), "n1: cerrada sí")
        XCTAssertEqual(AlarmPolicy.describe(ev(1, "device", to: "true", field: "on"), t), "n1: encendido sí")
        XCTAssertEqual(AlarmPolicy.describe(ev(1, "device", to: "true", field: "triggered"), t), "n1: activado sí")
        XCTAssertEqual(AlarmPolicy.describe(ev(1, "device", to: "7", field: "something_new"), t), "n1: something_new 7")
    }

    func testTheHistoryLineOfANodeAndOfTheModeHaveTheirOwnWords() {
        XCTAssertEqual(AlarmPolicy.describe(ev(1, "node", to: "online"), t), "n1: en línea")
        XCTAssertEqual(AlarmPolicy.describe(ev(1, "node", from: "offline", to: "online"), t), "n1: fuera de línea → en línea")
        XCTAssertEqual(AlarmPolicy.describe(ArmorEvent(id: 1, at: "", type: "mode", subject: "", from: nil, to: nil, targets: nil, mode: "disarmed"), t), "Sistema DESARMADO")
        XCTAssertEqual(AlarmPolicy.describe(ArmorEvent(id: 1, at: "", type: "mode", subject: "", from: nil, to: nil, targets: nil, mode: nil), t), "Sistema DESARMADO")
    }

    func testTheMemoryOfTheEventsToldStartsFromTheNewestOfAKnownPointAndNeverGoesBack() {
        let seen = SeenEvents(newest: 10)
        XCTAssertEqual(seen.last, 10)
        XCTAssertTrue(seen.fresh([ev(9), ev(10)]).isEmpty)
        XCTAssertEqual(seen.last, 10)
        XCTAssertEqual(seen.fresh([ev(12), ev(11), ev(10)]).map(\.id), [11, 12])
        XCTAssertEqual(seen.last, 12)
        XCTAssertTrue(seen.fresh([ev(11), ev(12)]).isEmpty)
        XCTAssertTrue(seen.fresh([]).isEmpty)
        XCTAssertEqual(seen.last, 12)
    }

    func testTheFirstCallWithNothingRecordsZeroSoTheNextEventIsTold() {
        let seen = SeenEvents()
        XCTAssertNil(seen.last)
        XCTAssertTrue(seen.fresh([]).isEmpty)
        XCTAssertEqual(seen.last, 0)
        XCTAssertEqual(seen.fresh([ev(1)]).map(\.id), [1])
        XCTAssertEqual(seen.last, 1)
    }

    func testTheCameraQualityIsTheLightOneFromOutsideInATileAndLeftToTheServerInTheFullView() {
        XCTAssertEqual(CameraQuality.requested(away: true, tile: true), "low")
        XCTAssertEqual(CameraQuality.requested(away: false, tile: true), "normal")
        XCTAssertEqual(CameraQuality.requested(away: true, tile: false), "auto")
        XCTAssertEqual(CameraQuality.requested(away: false, tile: false), "auto")
        XCTAssertEqual(CameraQuality.accepted, ["low", "normal", "auto"])
        for away in [true, false] { for tile in [true, false] { XCTAssertTrue(CameraQuality.accepted.contains(CameraQuality.requested(away: away, tile: tile))) } }
    }

    private func refusal(_ call: () async throws -> Void) async -> ArmorApiError? {
        do { try await call(); return nil } catch let error as ArmorApiError { return error } catch { return nil }
    }

    func testAnOlderServerAnswersNotSupportedToWhatTheDefaultsDoNotKnow() async {
        let api = FakeApi()
        let errors = [
            await refusal { try await api.endOtherSessions("o") },
            await refusal { _ = try await api.totpState("o") },
            await refusal { try await api.vpnRemovePeer("o", name: "p") },
            await refusal { _ = try await api.ddnsRemove("o") },
            await refusal { _ = try await api.batteryBook("o") },
            await refusal { _ = try await api.serviceBoard("o") },
            await refusal { _ = try await api.energyCheck("o") },
            await refusal { try await api.scanNetworkNow("o") },
            await refusal { try await api.forgetNode("o", id: "n") },
            await refusal { _ = try await api.mySessions("o") },
        ]
        XCTAssertEqual(errors.count, 10)
        for error in errors {
            XCTAssertEqual(error?.message, "not supported")
            XCTAssertNil(error?.status)
        }
    }

    func testTheListsThatAnOlderServerDoesNotHaveAreEmptyAndNotAFailure() async throws {
        let api = FakeApi()
        let refused = try await api.refusedBatteries("o")
        XCTAssertTrue(refused.isEmpty)
        let extras = try await api.solarExtras("o")
        XCTAssertEqual(extras, SolarExtras())
        XCTAssertTrue(extras.fullCharges.isEmpty)
        XCTAssertNil(extras.dongle)
    }

    func testATicketWithoutQualityAsksForAutoAndKeepsTheCamera() async throws {
        let api = FakeApi()
        let ticket = try await api.streamTicket("https://h", cameraId: "c1")
        XCTAssertEqual(ticket, "https://h/api/v1/cameras/c1/stream?ticket=t")
    }
}
