// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
import XCTest
@testable import ArmorCore

/// What the protocol answers by itself when a server (or a test double) does not offer a route: "not supported" with no status, and nothing recorded as a call.
final class ArmorApiDefaultsTests: XCTestCase {
    private func refusal(_ call: () async throws -> Void) async -> ArmorApiError? {
        do { try await call(); return nil } catch { return error as? ArmorApiError }
    }

    func testTheRoutesAnOlderServerDoesNotHaveAreRefusedAsNotSupportedWithNoStatusAndNoCode() async {
        let api = FakeApi()
        let errors = [
            await refusal { _ = try await api.noticeLevels("o") },
            await refusal { _ = try await api.setNoticeLevel("o", level: nil) },
            await refusal { try await api.setPresence("o", state: "home") },
            await refusal { _ = try await api.cameraStill("o", cameraId: "c", limit: 10) },
            await refusal { _ = try await api.voiceTurn("o", pcm: Data(), language: "es", voiceToken: "t") },
            await refusal { _ = try await api.mobileVoiceTurn("o", pcm: Data(), language: "es") },
            await refusal { _ = try await api.media("o") },
            await refusal { _ = try await api.dailySummary("o", date: "2030-01-01", language: "es") },
            await refusal { _ = try await api.heatmap("o", camera: nil) },
            await refusal { _ = try await api.solar("o") },
            await refusal { _ = try await api.energySubjects("o") },
            await refusal { _ = try await api.energyTopology("o") },
            await refusal { _ = try await api.electrical("o") },
            await refusal { _ = try await api.batteryOperations("o") },
            await refusal { _ = try await api.network("o") },
            await refusal { _ = try await api.services("o") },
            await refusal { _ = try await api.nodeHealth("o") },
            await refusal { _ = try await api.connections("o") },
            await refusal { _ = try await api.site("o") },
            await refusal { _ = try await api.nodePanelTicket("o", nodeId: "n") },
            await refusal { _ = try await api.nodeControlOperations("o") },
            await refusal { _ = try await api.machineUpdateState("o") },
            await refusal { _ = try await api.remoteCheck("o") },
        ]
        XCTAssertEqual(errors.count, 23)
        for error in errors {
            XCTAssertNotNil(error)
            XCTAssertEqual(error?.message, "not supported")
            XCTAssertNil(error?.status)
            XCTAssertEqual(error?.code, "")
            XCTAssertEqual(error?.isUnauthorized, false)
            XCTAssertEqual(error?.isElevationRequired, false)
        }
        XCTAssertTrue(api.calls.isEmpty)
    }

    func testTheDefaultsThatAreNotAFailureLeaveTheCallsAloneAndTheTicketKeepsTheCameraInItsAddress() async throws {
        let api = FakeApi()
        let refused = try await api.refusedBatteries("o")
        XCTAssertTrue(refused.isEmpty)
        let extras = try await api.solarExtras("o")
        XCTAssertEqual(extras, SolarExtras())
        let ticket = try await api.streamTicket("https://h", cameraId: "cam-7")
        XCTAssertTrue(ticket.contains("cam-7"))
        XCTAssertTrue(ticket.hasPrefix("https://h"))
    }

    func testTheSessionCookieKeepsItsNameAndValueAndTwoWithTheSameAreEqual() {
        let cookie = SessionCookie(name: "armor_studio_sid", value: "abc")
        XCTAssertEqual(cookie.name, "armor_studio_sid")
        XCTAssertEqual(cookie.value, "abc")
        XCTAssertEqual(cookie, SessionCookie(name: "armor_studio_sid", value: "abc"))
        XCTAssertNotEqual(cookie, SessionCookie(name: "armor_studio_sid", value: "abd"))
    }

    func testTheCameraQualityAskedForIsAlwaysOneTheServerAccepts() {
        for away in [true, false] {
            for tile in [true, false] { XCTAssertTrue(CameraQuality.accepted.contains(CameraQuality.requested(away: away, tile: tile))) }
        }
        XCTAssertFalse(CameraQuality.accepted.contains("high"))
        XCTAssertEqual(CameraQuality.accepted.count, 3)
    }
}
