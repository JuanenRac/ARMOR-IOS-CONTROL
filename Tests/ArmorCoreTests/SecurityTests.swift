// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
import XCTest
@testable import ArmorCore

final class SecurityTests: XCTestCase {
    private let a = "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="
    private let b = "BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB="
    private let c = "CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC="

    func testPinWellFormed() {
        XCTAssertTrue(PinStore.isWellFormed(a))
        XCTAssertFalse(PinStore.isWellFormed("short="))
        XCTAssertFalse(PinStore.isWellFormed(String(repeating: "A", count: 44)))
    }
    func testFirstUseThenTrustedThenMismatch() {
        let store = PinStore(MemoryStore())
        XCTAssertEqual(store.decide(host: "casa", chainPins: [a, b], systemTrusts: true), .firstUse(pin: b))
        store.add(b, for: "casa")
        XCTAssertEqual(store.decide(host: "casa", chainPins: [a, b], systemTrusts: true), .trusted)
        XCTAssertEqual(store.decide(host: "CASA", chainPins: [c], systemTrusts: true), .mismatch)
        XCTAssertEqual(store.decide(host: "casa", chainPins: [c], systemTrusts: false), .mismatch)
    }
    func testAPrivateAuthorityMustBePairedFirst() {
        let store = PinStore(MemoryStore())
        XCTAssertEqual(store.decide(host: "x", chainPins: [a, b], systemTrusts: false), .unknownAuthority(pin: b))
        XCTAssertEqual(store.decide(host: "x", chainPins: [], systemTrusts: true), .mismatch)
    }
    func testAStandAloneServerPinsItsOwnKey() {
        XCTAssertEqual(PinStore(MemoryStore()).decide(host: "x", chainPins: [a], systemTrusts: true), .firstUse(pin: a))
    }
    func testAPinInAChainTheSystemDoesNotTrustCountsOnlyWhenTheChainWasVerifiedToIt() {
        let store = PinStore(MemoryStore())
        store.add(b, for: "casa")
        // a forged leaf with a copy of the paired authority behind it: nothing proved the path, so the pin does not count
        XCTAssertEqual(store.decide(host: "casa", chainPins: [a, b], systemTrusts: false, verifiedPins: []), .mismatch)
        XCTAssertEqual(store.decide(host: "casa", chainPins: [a, b], systemTrusts: false, verifiedPins: [b]), .trusted)
        // what the system trusts needs no second proof
        XCTAssertEqual(store.decide(host: "casa", chainPins: [a, b], systemTrusts: true, verifiedPins: []), .trusted)
    }
    func testTheAuthorityNamedByTheQrPairsOnlyWhenTheChainWasVerifiedToIt() {
        let store = PinStore(MemoryStore())
        let leaf = String(repeating: "1", count: 64), authority = String(repeating: "2", count: 64)
        store.expectAuthority(authority, for: "casa")
        XCTAssertEqual(store.decide(host: "casa", chainPins: [a, b], systemTrusts: false, chainFingerprints: [leaf, authority], verifiedPins: []), .unknownAuthority(pin: b))
        XCTAssertEqual(store.decide(host: "casa", chainPins: [a, b], systemTrusts: false, chainFingerprints: [leaf, authority], verifiedPins: [b]), .firstUse(pin: b))
    }
    func testStrictChainIsOnByDefaultAndCanBeTurnedOff() {
        let store = PinStore(MemoryStore())
        XCTAssertTrue(store.strictChain)
        store.strictChain = false
        XCTAssertFalse(store.strictChain)
        XCTAssertEqual(store.strictVerdict(host: "casa", chainCertificates: [], leadsTo: { _ in true }), .off)
    }
    func testANewPairingKeepsItsCertificateAndTheChainMustLeadToIt() {
        let store = PinStore(MemoryStore())
        let leaf = Data([1, 2, 3]), authority = Data([4, 5, 6]), forged = Data([7, 8, 9])
        store.add(b, for: "casa")
        XCTAssertFalse(store.isLegacy(for: "casa"))
        XCTAssertEqual(store.strictVerdict(host: "casa", chainCertificates: [leaf, authority], leadsTo: { _ in true }), .capture)
        store.setCertificate(authority, for: "casa")
        XCTAssertEqual(store.certificate(for: "casa"), authority)
        XCTAssertEqual(store.strictVerdict(host: "casa", chainCertificates: [leaf, authority], leadsTo: { $0 == authority }), .verified)
        // a chain that does not hold the kept certificate, or one the system cannot walk to it, is refused
        XCTAssertEqual(store.strictVerdict(host: "casa", chainCertificates: [leaf, forged], leadsTo: { _ in true }), .broken)
        XCTAssertEqual(store.strictVerdict(host: "casa", chainCertificates: [forged, authority], leadsTo: { _ in false }), .broken)
    }
    func testAnOldPinWithoutACertificateKeepsWorkingAndIsReported() {
        let memory = MemoryStore()
        memory.put("pin_casa", b)   // written before certificates were kept
        let store = PinStore(memory)
        XCTAssertTrue(store.isLegacy(for: "casa"))
        XCTAssertEqual(store.strictVerdict(host: "casa", chainCertificates: [Data([1])], leadsTo: { _ in false }), .legacy)
        store.clear(for: "casa")
        XCTAssertNil(store.certificate(for: "casa"))
        XCTAssertFalse(store.isLegacy(for: "casa"))
    }
    func testAHostKeepsFourPinsAndCanBeCleared() {
        let store = PinStore(MemoryStore())
        let d = "DDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDD=", e = "EEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEE="
        for pin in [a, b, c, d, e] { store.add(pin, for: "h") }
        XCTAssertEqual(store.pins(for: "h").count, 4)
        XCTAssertFalse(store.pins(for: "h").contains(a))
        store.add("garbage", for: "h")
        XCTAssertEqual(store.pins(for: "h").count, 4)
        store.clear(for: "h")
        XCTAssertTrue(store.pins(for: "h").isEmpty)
    }
    func testQrCode() {
        XCTAssertEqual(PinStore.parseQr("armor-pin:\(a)")?.pin, a)
        XCTAssertNil(PinStore.parseQr("armor-pin:\(a)")?.host)
        let withHost = PinStore.parseQr("armor-pin:casa.duckdns.org:\(a)")
        XCTAssertEqual(withHost?.host, "casa.duckdns.org")
        XCTAssertEqual(withHost?.pin, a)
        XCTAssertNil(PinStore.parseQr("https://evil.example"))
        XCTAssertNil(PinStore.parseQr("armor-pin:nope"))
    }

    func testVaultKeepsSessionPerServerAndForgets() {
        let vault = SessionVault(secrets: MemorySecrets(), prefs: MemoryStore())
        vault.saveSession(SessionCookie(name: "armor_studio_sid", value: "v"), origin: "http://a:1")
        XCTAssertEqual(vault.loadSession(origin: "http://a:1")?.value, "v")
        XCTAssertNil(vault.loadSession(origin: "http://other:1"))
        vault.rememberLogin(origin: "http://a:1", username: "ana", password: "pw")
        XCTAssertEqual(vault.rememberedLogin(origin: "http://a:1"), RememberedLogin(username: "ana", password: "pw"))
        vault.forgetAll()
        XCTAssertNil(vault.loadSession(origin: "http://a:1"))
        XCTAssertNil(vault.rememberedLogin(origin: "http://a:1"))
    }
    func testAReinstalledAppForgetsWhatTheKeychainKeptButAnUpdatedOneKeepsIt() {
        let secrets = MemorySecrets()
        let vault = SessionVault(secrets: secrets, prefs: MemoryStore())
        vault.saveSession(SessionCookie(name: "n", value: "one"), origin: "https://house:1")
        vault.rememberLogin(origin: "https://house:1", username: "ana", password: "pw")
        XCTAssertTrue(vault.forgetIfReinstalled(hasOtherSettings: false))
        XCTAssertTrue(secrets.items.isEmpty)
        vault.saveSession(SessionCookie(name: "n", value: "two"), origin: "https://house:1")
        XCTAssertFalse(vault.forgetIfReinstalled(hasOtherSettings: false), "later starts do nothing")
        XCTAssertEqual(vault.loadSession(origin: "https://house:1")?.value, "two")

        let updated = SessionVault(secrets: MemorySecrets(), prefs: MemoryStore())
        updated.saveSession(SessionCookie(name: "n", value: "one"), origin: "https://house:1")
        XCTAssertFalse(updated.forgetIfReinstalled(hasOtherSettings: true))
        XCTAssertEqual(updated.loadSession(origin: "https://house:1")?.value, "one")
    }
    func testVaultKeepsTheSessionOfEachServerAndForgetsOneAtATime() {
        let vault = SessionVault(secrets: MemorySecrets(), prefs: MemoryStore())
        vault.saveSession(SessionCookie(name: "n", value: "one"), origin: "https://house:1")
        vault.saveSession(SessionCookie(name: "n", value: "two"), origin: "https://workshop:1")
        XCTAssertEqual(vault.origins(), ["https://house:1", "https://workshop:1"])
        XCTAssertEqual(vault.loadSession(origin: "https://house:1")?.value, "one", "the server saved first keeps its own session")
        XCTAssertEqual(vault.loadSession(origin: "https://workshop:1")?.value, "two")
        vault.saveSession(SessionCookie(name: "n", value: "one-again"), origin: "https://house:1")
        XCTAssertEqual(vault.origins().count, 2, "a server is listed once")
        vault.forget(origin: "https://house:1")
        XCTAssertNil(vault.loadSession(origin: "https://house:1"))
        XCTAssertEqual(vault.loadSession(origin: "https://workshop:1")?.value, "two")
        XCTAssertEqual(vault.origins(), ["https://workshop:1"])
    }
    func testSigningOutForgetsOnlyTheServerInUseAndForgetAllForgetsEveryServer() {
        let vault = SessionVault(secrets: MemorySecrets(), prefs: MemoryStore())
        vault.saveSession(SessionCookie(name: "n", value: "one"), origin: "https://house:1")
        vault.saveSession(SessionCookie(name: "n", value: "two"), origin: "https://workshop:1")
        vault.dropSession()
        XCTAssertNil(vault.loadSession(origin: "https://workshop:1"), "the one in use is signed out")
        XCTAssertEqual(vault.loadSession(origin: "https://house:1")?.value, "one", "the other keeps its session")
        vault.forgetAll()
        XCTAssertNil(vault.loadSession(origin: "https://house:1"))
        XCTAssertEqual(vault.origins(), [])
    }
    func testASessionKeptBeforeTheListStillLoads() {
        let secrets = MemorySecrets()
        secrets.write("session_cookie", "o\u{1F}n\u{1F}v", tiedToUnlock: false)
        let vault = SessionVault(secrets: secrets, prefs: MemoryStore())
        XCTAssertEqual(vault.loadSession(origin: "o")?.value, "v")
        XCTAssertNil(vault.loadSession(origin: "other"))
        vault.dropSession()
        XCTAssertNil(vault.loadSession(origin: "o"))
    }
    func testEveryServerSessionMovesWithTheUnlockOption() {
        let secrets = MemorySecrets()
        let vault = SessionVault(secrets: secrets, prefs: MemoryStore())
        vault.saveSession(SessionCookie(name: "n", value: "one"), origin: "a")
        vault.saveSession(SessionCookie(name: "n", value: "two"), origin: "b")
        XCTAssertTrue(vault.setTiedToUnlock(true))
        for key in ["session_cookie", "session_cookie|a", "session_cookie|b", "session_origins"] { XCTAssertEqual(secrets.items[key]?.tied, true, key) }
        secrets.phoneLocked = true
        XCTAssertFalse(vault.readable())
        XCTAssertEqual(vault.origins(), [], "locked is not lost, only unreadable")
        secrets.phoneLocked = false
        XCTAssertEqual(vault.origins(), ["a", "b"])
    }
    func testTyingTheKeyToTheUnlockMovesWhatIsKeptAndLeavesItAloneWhileLocked() {
        let secrets = MemorySecrets()
        let vault = SessionVault(secrets: secrets, prefs: MemoryStore())
        XCTAssertFalse(vault.tiedToUnlock)
        vault.saveSession(SessionCookie(name: "n", value: "v"), origin: "o")
        XCTAssertEqual(secrets.items["session_cookie"]?.tied, false)
        XCTAssertTrue(vault.setTiedToUnlock(true))
        XCTAssertEqual(secrets.items["session_cookie"]?.tied, true)
        secrets.phoneLocked = true
        XCTAssertFalse(vault.readable())
        XCTAssertNil(vault.loadSession(origin: "o"))
        XCTAssertFalse(vault.setTiedToUnlock(false))
        XCTAssertTrue(vault.tiedToUnlock)
        XCTAssertNotNil(secrets.items["session_cookie"], "locked is not lost")
        secrets.phoneLocked = false
        XCTAssertTrue(vault.setTiedToUnlock(false))
        XCTAssertEqual(secrets.items["session_cookie"]?.tied, false)
    }
}
