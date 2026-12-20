// ARMOR-IOS-CONTROL - confirming an alarm from its notice asks for the phone to be unlocked unless the person turned that off (as in the Android app).
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>. GPL-3.0-or-later.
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

    func testAConfirmationFromTheWatchIsRefusedOnlyWhileThePhoneIsLockedAndTheUnlockIsWanted() {
        XCTAssertTrue(AlarmConfirmLock.watchRefused(required: true, phoneLocked: true))
        XCTAssertFalse(AlarmConfirmLock.watchRefused(required: true, phoneLocked: false))
        XCTAssertFalse(AlarmConfirmLock.watchRefused(required: false, phoneLocked: true))
        XCTAssertFalse(AlarmConfirmLock.watchRefused(required: false, phoneLocked: false))
    }
}
