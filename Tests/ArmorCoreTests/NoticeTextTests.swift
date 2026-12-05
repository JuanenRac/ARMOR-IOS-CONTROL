// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import XCTest
@testable import ArmorCore

final class NoticeTextTests: XCTestCase {
    func testTheTextIsShownUntilThePersonHidesIt() {
        let store = MemoryStore()
        XCTAssertFalse(NoticeText.hidden(store))
        NoticeText.setHidden(store, true)
        XCTAssertTrue(NoticeText.hidden(store))
        NoticeText.setHidden(store, false)
        XCTAssertFalse(NoticeText.hidden(store))
    }

    func testAHiddenNoticeSaysNothingOfTheAlarmInTheLanguageOfTheApp() {
        let translator = Translator(language: "en")
        let own = NoticeText.shown(title: "Smoke", body: "Kitchen", hidden: false, translator: translator)
        XCTAssertEqual(own, NoticeText.Shown(title: "Smoke", body: "Kitchen"))
        let hidden = NoticeText.shown(title: "Smoke", body: "Kitchen", hidden: true, translator: translator)
        XCTAssertEqual(hidden, NoticeText.Shown(title: "A.R.M.O.R.", body: "New notice"))
        XCTAssertEqual(NoticeText.replacement(Translator(language: "pt")).body, "Novo aviso")
        XCTAssertEqual(NoticeText.spoken(title: "Smoke", body: "Kitchen", hidden: true, translator: translator), "New notice")
        XCTAssertEqual(NoticeText.spoken(title: "Smoke", body: "Kitchen", hidden: false, translator: translator), "Smoke. Kitchen")
    }
}
