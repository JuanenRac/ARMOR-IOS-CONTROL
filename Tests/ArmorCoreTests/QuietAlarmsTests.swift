// ARMOR-IOS-CONTROL - a battery alarm the server keeps discreet is a mark: no banner, no count (the same cases as the Android app).
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import Foundation
import XCTest
@testable import ArmorCore

final class QuietAlarmsTests: XCTestCase {
    private let t = plain()

    private func alarm(_ id: String, _ quiet: String? = nil, by: String? = nil) -> Alarm {
        Alarm(id: id, sourceType: "solar", sourceId: "solar-1/bank-1", severity: "high", code: "solar_battery_alarm", raisedAt: "2030-01-01T10:00:00Z", acknowledgedBy: by, cleared: false, detail: [], falseAlarm: nil, quiet: quiet)
    }

    private func json(_ quiet: Any?) -> JSON {
        var out: JSON = ["id": "a1", "source": ["type": "solar", "id": "solar-1/bank-1"] as JSON, "severity": "high", "code": "solar_battery_alarm", "raised_at": "2030-01-01T10:00:00Z"]
        if let quiet { out["quiet"] = quiet }
        return out
    }

    func testTheServerSaysHowDiscreetAnAlarmIs() {
        XCTAssertEqual(Alarm.parse(json("silenced"))?.quiet, "silenced")
        XCTAssertNil(Alarm.parse(json(nil))?.quiet)
        XCTAssertNil(Alarm.parse(json(NSNull()))?.quiet)
    }

    func testAQuietAlarmMakesNoBannerAndIsNotCounted() {
        let list = [alarm("a", "new"), alarm("b", "known"), alarm("c", "silenced")]
        XCTAssertNil(AlarmBannerPolicy.from(list, closedKey: nil, t))
        XCTAssertEqual(AlarmBannerPolicy.waiting(list + [alarm("d")]).map { $0.id }, ["d"])
        XCTAssertEqual(AlarmBannerPolicy.from(list + [alarm("d")], closedKey: nil, t)?.count, 1)
    }

    func testTheMarkSaysNewBeforeKnownAndNothingForSilencedOrSeen() {
        XCTAssertEqual(BatteryMark.of([alarm("a", "known"), alarm("b", "new")]), "new")
        XCTAssertEqual(BatteryMark.of([alarm("a", "known"), alarm("b", "silenced")]), "known")
        XCTAssertNil(BatteryMark.of([alarm("a", "silenced"), alarm("b", "new", by: "ana"), alarm("c")]))
    }

    func testEachKindOfQuietHasItsOwnWords() {
        XCTAssertNotEqual(BatteryMark.text("new", t), BatteryMark.text("known", t))
        XCTAssertNotEqual(BatteryMark.text("known", t), BatteryMark.text("silenced", t))
    }
}
