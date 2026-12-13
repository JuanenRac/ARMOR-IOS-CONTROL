// ARMOR-IOS-CONTROL - what a notice says on a locked phone: everything by default, only that something arrived when the person asks for it.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>. GPL-3.0-or-later.
import Foundation
import XCTest
@testable import ArmorCore

final class NoticePrivacyTests: XCTestCase {
    func testTheTextShowsByDefaultAndTheChoiceIsKept() {
        let store = MemoryStore()
        XCTAssertFalse(NoticePrivacy.hidden(store))
        NoticePrivacy.setHidden(store, true)
        XCTAssertTrue(NoticePrivacy.hidden(store))
        NoticePrivacy.setHidden(store, false)
        XCTAssertFalse(NoticePrivacy.hidden(store))
    }

    func testAHiddenNoticeCarriesNothingOfTheAlarm() {
        let generic = (title: "A.R.M.O.R.", text: "There is a new notice")
        let shown = NoticePrivacy.shown(title: "Intrusion in the garage", text: "Disarmed by Ana", hidden: false, generic: generic)
        XCTAssertEqual(shown.title, "Intrusion in the garage")
        XCTAssertEqual(shown.text, "Disarmed by Ana")
        let hidden = NoticePrivacy.shown(title: "Intrusion in the garage", text: "Disarmed by Ana", hidden: true, generic: generic)
        XCTAssertEqual(hidden.title, "A.R.M.O.R.")
        XCTAssertEqual(hidden.text, "There is a new notice")
    }

    func testTheVoiceSaysOnlyThatThereIsANewNoticeWhileHidden() {
        XCTAssertEqual(NoticePrivacy.spoken(title: "Smoke", text: "Kitchen", hidden: true, generic: "New notice"), "New notice")
        XCTAssertEqual(NoticePrivacy.spoken(title: "Smoke", text: "Kitchen", hidden: false, generic: "New notice"), "Smoke. Kitchen")
    }
}
