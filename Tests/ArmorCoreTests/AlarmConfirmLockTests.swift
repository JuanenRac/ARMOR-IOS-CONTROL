// ARMOR-IOS-CONTROL - confirming an alarm from its notice asks for the phone to be unlocked unless the person turned that off (as in the Android app).
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D). GPL-3.0-or-later.
import Foundation
import XCTest
@testable import ArmorCore

final class AlarmConfirmLockTests: XCTestCase {
    func testUnlockingIsRequiredByDefaultAndTheChoiceIsKept() {
        let store = MemoryStore()
        XCTAssertTrue(AlarmConfirmLock.required(store))
        AlarmConfirmLock.setRequired(store, false)
        XCTAssertFalse(AlarmConfirmLock.required(store))
        AlarmConfirmLock.setRequired(store, true)
        XCTAssertTrue(AlarmConfirmLock.required(store))
    }
}
