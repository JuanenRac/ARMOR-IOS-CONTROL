// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
import XCTest
@testable import ArmorCore

/// The battery service mode of the phone: the phases of the shared table, the two stickers, the warnings, the rules of a new battery, the book, the orders, the move between groups and what the
/// watch is told. The same checks as the Android app, with the same vectors. Written without a Mac: not run yet.
final class BatteryServiceTests: XCTestCase {
    private func group(_ serials: [String?], node: String = "solar-1", device: String = "battery-1", brand: String = "pylontech") -> ServiceGroup {
        ServiceGroup(node: node, device: device, name: device, brand: brand, modules: serials.enumerated().map { ServiceModule(n: $0.offset + 1, serial: $0.element, voltageV: 51.2) }, example: false)
    }
    private var eight: ServiceGroup { group((1...8).map { "S\($0)" }) }

    private func session(_ over: JSON = [:]) -> ServiceSession {
        var json: JSON = ["node": "solar-1", "device": "battery-1", "session_id": "0123456789abcdef", "case": "short", "phase": "preparing", "group_data": "reading", "elapsed_s": 0, "expected_s": 3600,
                          "overdue": false, "question": "none", "by": "ana", "at_ms": 1_700_000_000_000]
        for (key, value) in over { json[key] = value }
        return ServiceParser.session(json)!
    }

    private func strings(_ value: Any?) -> [String] { (value as? [Any])?.compactMap { $0 as? String } ?? [] }

    // MARK: the phases: the table of the shared contract

    func testThePhasesAreTheTableOfTheSharedContract() throws {
        let table = try fixture("service_phases")
        XCTAssertEqual(strings(table["phases"]), ServicePhases.all)
        let transitions = table["transitions"] as? JSON ?? [:]
        for phase in ServicePhases.all { XCTAssertEqual(strings(transitions[phase]), ServicePhases.transitions[phase], phase) }
        let cases = table["cases"] as? [String: JSON] ?? [:]
        XCTAssertEqual(cases.count, ServicePhases.allCases.count)
        for name in ServicePhases.allCases {
            XCTAssertEqual(strings(cases[name]?["path"]), ServicePhases.casePath[name], name)
            XCTAssertEqual(strings(cases[name]?["outcomes"]), ServicePhases.caseOutcomes[name], name)
        }
        let questions = table["questions"] as? [String: JSON] ?? [:]
        for (question, row) in questions { XCTAssertEqual(strings(row["answers"]), ServicePhases.questionAnswers[question], question) }
        XCTAssertEqual(questions.count, ServicePhases.questionAnswers.count)
        let moves = table["moves"] as? JSON ?? [:]
        XCTAssertEqual(moves["out"] as? String, ServicePhases.moveOut)
        XCTAssertEqual(moves["in"] as? String, ServicePhases.moveIn)
        XCTAssertEqual(strings(moves["warnings"]), ServicePhases.linkWarnings)
    }

    func testEveryCaseWalksAValidPathAndTheFinalPhasesHaveNoExit() {
        for (name, path) in ServicePhases.casePath {
            for (from, to) in zip(path, path.dropFirst()) { XCTAssertTrue(ServicePhases.transitions[from]?.contains(to) == true, "\(name) \(from) -> \(to)") }
        }
        XCTAssertEqual(ServicePhases.transitions["closed"], [])
        XCTAssertEqual(ServicePhases.transitions["cancelled"], [])
        XCTAssertFalse(ServicePhases.isOpen("closed"))
        XCTAssertTrue(ServicePhases.isOpen("verifying"))
    }

    func testTheStepTheCaseTakesNextAndTheOnesThePersonMayChoose() {
        XCTAssertEqual(ServicePhases.expectedStep(caseName: "short", phase: "preparing"), "group_off")
        XCTAssertEqual(ServicePhases.expectedStep(caseName: "short", phase: "removed"), "group_on")
        XCTAssertEqual(ServicePhases.expectedStep(caseName: "long", phase: "removed"), "rewired")
        XCTAssertNil(ServicePhases.expectedStep(caseName: "short", phase: "verifying"))
        XCTAssertNil(ServicePhases.expectedStep(caseName: "swap", phase: "awaiting_answer"))
        XCTAssertNil(ServicePhases.expectedStep(caseName: "short", phase: "closed"))
        XCTAssertEqual(ServicePhases.nextSteps("removed"), ["rewired", "group_on"])
        XCTAssertEqual(ServicePhases.nextSteps("preparing"), ["group_off"])
        XCTAssertEqual(ServicePhases.progress(caseName: "short", phase: "preparing").index, 0)
        XCTAssertEqual(ServicePhases.progress(caseName: "short", phase: "closed").index, 5)
        XCTAssertEqual(ServicePhases.progress(caseName: "swap", phase: "closed").total, 7)
    }

    func testAnOperatorCannotLeaveABatteryRetiredAndOnlyAnAdministratorMoves() {
        XCTAssertEqual(ServiceRules.answersAllowed("overdue", isAdmin: true), ["keep_waiting", "leave_retired"])
        XCTAssertEqual(ServiceRules.answersAllowed("overdue", isAdmin: false), ["keep_waiting"])
        XCTAssertEqual(ServiceRules.answersAllowed("serial_conflict", isAdmin: false), ["check_cable"])
        XCTAssertTrue(ServiceRules.answersAllowed("none", isAdmin: true).isEmpty)
        XCTAssertEqual(ServiceRules.casesFor(isAdmin: false), ["short", "add"])
        XCTAssertEqual(ServiceRules.casesFor(isAdmin: true), ServicePhases.cases + ["move_out"])
    }

    // MARK: the two stickers

    func testTheStickerOfABatteryIsWrittenAndReadAsTheScreenAndTheOtherClientsDoIt() throws {
        let vectors = try fixture("battery_code_vectors")
        for item in vectors.objects("encode") {
            let code = item.str("code"), brand = item.str("brand"), serial = item.str("serial")
            XCTAssertEqual(ServiceCodes.encodeBattery(brand: brand, serial: serial), code)
            XCTAssertEqual(ServiceCodes.decodeBattery(code), .battery(brand: brand, serial: serial))
        }
        for item in vectors.objects("decode") { XCTAssertEqual(ServiceCodes.decodeBattery(item.str("code")), .battery(brand: item.str("brand"), serial: item.str("serial"))) }
        for bad in strings(vectors["reject"]) { XCTAssertNil(ServiceCodes.decodeBattery(bad), bad) }
        for item in vectors.objects("brand_id") { XCTAssertEqual(ServiceCodes.brandId(item.str("maker")), item.str("brand")) }
    }

    func testTheStickerOfASlotIsTheNodeTheGroupAndThePositionAndNothingElse() {
        XCTAssertEqual(ServiceCodes.encodeSlot(node: "solar-1", device: "battery-1", position: 4), "ARMOR-SLOT:solar-1:battery-1:4")
        XCTAssertEqual(ServiceCodes.decodeSlot("ARMOR-SLOT:solar-1:battery-1:4"), .slot(node: "solar-1", device: "battery-1", position: 4))
        XCTAssertEqual(ServiceCodes.decodeSlot(ServiceCodes.encodeSlot(node: "n", device: "d", position: 16)), .slot(node: "n", device: "d", position: 16))
        for bad in ["", "ARMOR-BAT:pylontech:PPT1", "ARMOR-SLOT:", "ARMOR-SLOT:solar-1:battery-1", "ARMOR-SLOT:solar-1:battery-1:0", "ARMOR-SLOT:solar-1:battery-1:17", "ARMOR-SLOT:solar-1:battery-1:04",
                    "ARMOR-SLOT:solar-1:battery-1:4:5", "ARMOR-SLOT:Solar-1:battery-1:4", "ARMOR-SLOT:solar-1:battery-1:-1", "armor-slot:solar-1:battery-1:4", " ARMOR-SLOT:solar-1:battery-1:4"] {
            XCTAssertNil(ServiceCodes.decodeSlot(bad), bad)
        }
        XCTAssertNil(ServiceCodes.encodeSlot(node: "Solar", device: "d", position: 1))
        XCTAssertNil(ServiceCodes.encodeSlot(node: "n", device: "d", position: 0))
        XCTAssertNil(ServiceCodes.encodeSlot(node: "n", device: "d", position: 17))
        XCTAssertNil(ServiceCodes.decodeSlot(nil))
        XCTAssertNil(ServiceCodes.decodeBattery(nil))
    }

    func testAScannedTextIsToldApartAndOtherCodesAreNotEitherSticker() {
        if case .battery = ServiceCodes.classify("ARMOR-BAT:pylontech:PPT1") {} else { XCTFail("a battery") }
        if case .slot = ServiceCodes.classify("ARMOR-SLOT:solar-1:battery-1:2") {} else { XCTFail("a slot") }
        XCTAssertEqual(ServiceCodes.classify("https://example.org"), .other)
        XCTAssertEqual(ServiceCodes.classify(nil), .other)
        XCTAssertNil(ServiceCodes.encodeBattery(brand: "", serial: "x"))
        XCTAssertNil(ServiceCodes.encodeBattery(brand: "a", serial: String(repeating: "x", count: 65)))
    }

    // MARK: what the person is told, and what is checked

    func testTakingTheMasterAwayTakesTheCommunicationOfTheWholeGroup() {
        let effect = ServiceRules.chainEffect(eight, position: 1, caseName: "short")
        XCTAssertTrue(effect.warnings.contains("master_removal"))
        XCTAssertFalse(effect.warnings.contains("chain_cut"))
        XCTAssertEqual(effect.blindFrom, 1); XCTAssertEqual(effect.blindTo, 8); XCTAssertEqual(effect.blindCount, 8)
    }

    func testAModuleOfTheMiddleCutsTheChainFromItAndABridgeIsPossible() {
        let effect = ServiceRules.chainEffect(eight, position: 4, caseName: "long")
        XCTAssertEqual(effect.warnings, ["current_flowing", "power_cycle_required", "chain_cut", "bridge_possible", "voltage_check_needed"])
        XCTAssertEqual(effect.blindFrom, 4); XCTAssertEqual(effect.blindTo, 8); XCTAssertEqual(effect.blindCount, 5)
    }

    func testTheLastModuleCutsNothingAndAddingOrMovingInCutsNothingEither() {
        let last = ServiceRules.chainEffect(eight, position: 8, caseName: "short")
        XCTAssertNil(last.blindFrom); XCTAssertEqual(last.blindCount, 0); XCTAssertFalse(last.warnings.contains("chain_cut"))
        for name in ["add", "move_in"] {
            let effect = ServiceRules.chainEffect(eight, position: 4, caseName: name)
            XCTAssertNil(effect.blindFrom); XCTAssertFalse(effect.warnings.contains("master_removal")); XCTAssertFalse(effect.warnings.contains("bridge_possible"))
            XCTAssertTrue(effect.warnings.contains("voltage_check_needed"))
        }
        XCTAssertNotNil(ServiceRules.chainEffect(eight, position: 4, caseName: "move_out").blindFrom)
    }

    func testTheStickersOfTheSlotAndOfTheBatteryAreComparedWithWhatWasChosenAndNothingBlocks() {
        let slot = Scanned.slot(node: "solar-1", device: "battery-1", position: 4)
        let battery = Scanned.battery(brand: "pylontech", serial: "S4")
        XCTAssertEqual(ServiceRules.checkRemoval(node: "solar-1", device: "battery-1", position: 4, serial: "S4", brand: "pylontech", slot: slot, battery: battery), [])
        XCTAssertEqual(ServiceRules.checkRemoval(node: "solar-2", device: "battery-1", position: 4, serial: "S4", brand: "pylontech", slot: slot, battery: battery), ["slot_other_group"])
        XCTAssertEqual(ServiceRules.checkRemoval(node: "solar-1", device: "battery-1", position: 5, serial: "S4", brand: "pylontech", slot: slot, battery: battery), ["slot_other_position"])
        XCTAssertEqual(ServiceRules.checkRemoval(node: "solar-1", device: "battery-1", position: 4, serial: "S9", brand: "pylontech", slot: nil, battery: battery), ["battery_other_serial"])
        XCTAssertEqual(ServiceRules.checkRemoval(node: "solar-1", device: "battery-1", position: 4, serial: "S4", brand: "deye", slot: nil, battery: battery), ["battery_other_brand"])
        XCTAssertEqual(ServiceRules.checkRemoval(node: "solar-1", device: "battery-1", position: 4, serial: "s4", brand: "unknown", slot: nil, battery: battery), [])
    }

    func testANewBatteryIsRegisteredOnlyFromItsStickerAndNeverTwice() {
        XCTAssertEqual(ServiceRules.newBatteryReady(nil, current: []).reason, "no_scan")
        XCTAssertEqual(ServiceRules.newBatteryReady(.other, current: []).reason, "not_battery")
        XCTAssertEqual(ServiceRules.newBatteryReady(.slot(node: "n", device: "d", position: 1), current: []).reason, "not_battery")
        let fresh = Scanned.battery(brand: "pylontech", serial: "NEW1")
        XCTAssertEqual(ServiceRules.newBatteryReady(fresh, current: ["S1"]), NewBattery(ok: true, serial: "NEW1"))
        XCTAssertEqual(ServiceRules.newBatteryReady(.battery(brand: "pylontech", serial: "s1"), current: ["S1"]).reason, "already_in_group")
        XCTAssertEqual(ServiceRules.newBatteryReady(fresh, current: [], elsewhere: ["new1"]).reason, "serial_conflict")
        XCTAssertEqual(ServiceRules.newBatteryReady(.battery(brand: "pylontech", serial: "a b"), current: []).reason, "unsendable")
    }

    func testTheKeyOfABatteryWithNoSerialStartsWithTheReservedPrefix() {
        XCTAssertTrue(ServiceRules.isSynthetic("SYN-7K2"))
        XCTAssertFalse(ServiceRules.isSynthetic("SYN-"))
        XCTAssertFalse(ServiceRules.isSynthetic("syn-7k2"))
        XCTAssertTrue(ServiceRules.isReserved("syn-7k2"))
        XCTAssertFalse(ServiceRules.serialSendable("syn-7k2"))   // a real serial may not take the prefix, in any case
        XCTAssertTrue(ServiceRules.serialSendable("SYN-7K2"))
        XCTAssertEqual(ServiceRules.syntheticKey("  Garage 2 "), "SYN-Garage-2")
        XCTAssertNil(ServiceRules.syntheticKey("   "))
        XCTAssertFalse(ServiceRules.serialSendable(String(repeating: "A", count: 25)))
    }

    func testTheGroupsAreReadFromTheSolarEquipmentInTheOrderOfTheChain() throws {
        var root = JSON()
        root["devices"] = [["node_id": "solar-1", "device": "battery-1", "kind": "battery", "received_at": "", "stale": false,
                            "reading": ["kind": "battery", "node_id": "solar-1", "device": "battery-1", "manufacturer": "Pylontech", "modules": 2,
                                        "stack": [["n": 2, "present": true, "serial": "S2"], ["n": 1, "present": true, "serial": "S1"]]]]]
        let groups = ServiceRules.groups(SolarParser.overview(root))
        XCTAssertEqual(groups.count, 1)
        XCTAssertEqual(groups[0].brand, "pylontech")
        XCTAssertEqual(groups[0].modules.map { $0.serial }, ["S1", "S2"])
        XCTAssertEqual(groups[0].master, 1)
    }

    func testTheReminderComesBackEveryHourAndOnlyForAnOpenSessionThatWentOver() {
        let late = session(["overdue": true])
        XCTAssertTrue(ServiceRules.reminderDue(late, nowMs: 1_000, lastShownMs: nil))
        XCTAssertFalse(ServiceRules.reminderDue(late, nowMs: 1_000 + 59 * 60_000, lastShownMs: 1_000))
        XCTAssertTrue(ServiceRules.reminderDue(late, nowMs: 1_000 + 60 * 60_000, lastShownMs: 1_000))
        XCTAssertFalse(ServiceRules.reminderDue(session(), nowMs: 1_000, lastShownMs: nil))
        XCTAssertFalse(ServiceRules.reminderDue(session(["overdue": true, "phase": "closed"]), nowMs: 1_000, lastShownMs: nil))
        XCTAssertTrue(ServiceRules.reminderDue(session(["elapsed_s": 4000]), nowMs: 1_000, lastShownMs: nil))
    }

    func testDurationsAreToldShort() {
        XCTAssertEqual(ServiceRules.durationText(45), "45 s")
        XCTAssertEqual(ServiceRules.durationText(720), "12 min")
        XCTAssertEqual(ServiceRules.durationText(3900), "1 h 05 min")
        XCTAssertEqual(ServiceRules.durationText(90_000), "1 d 1 h")
        XCTAssertEqual(ServiceRules.durationText(-3), "0 s")
    }

    // MARK: what the server says

    func testASessionOfTheListCarriesTheLinkTheMadeUpKeyAndTheSerialsSeenTwice() {
        let s = session(["case": "move_out", "phase": "closed", "outcome": "moved_out", "battery": "SYN-7K2", "synthetic": true, "brand": "ant", "position": 3,
                         "link_session_id": "00112233445566ff", "link_warning": "no_partner", "serial_conflict": ["PPT4"], "modules_seen": [["n": 1, "serial": "S1"]]])
        XCTAssertEqual(s.batterySerial, "SYN-7K2"); XCTAssertEqual(s.batteryBrand, "ant"); XCTAssertTrue(s.synthetic)
        XCTAssertEqual(s.linkSessionId, "00112233445566ff"); XCTAssertEqual(s.linkWarning, "no_partner"); XCTAssertEqual(s.serialConflict, ["PPT4"])
        XCTAssertEqual(s.modulesSeen, [ServiceSeen(n: 1, serial: "S1")])
        XCTAssertFalse(s.isOpen)
        let published = session(["battery": ["serial": "PPT4", "brand": "pylontech", "synthetic": false]])   // the node's own state tells it as an object
        XCTAssertEqual(published.batterySerial, "PPT4"); XCTAssertEqual(published.batteryBrand, "pylontech"); XCTAssertFalse(published.synthetic)
    }

    func testAnUnfinishedSessionOrOrderIsLeftOutAndAMissingFieldTakesItsDefault() {
        XCTAssertNil(ServiceParser.session(["node": "n", "device": "d"]))
        XCTAssertNil(ServiceParser.order(["id": "1"]))
        let board = ServiceParser.board(["enabled": true, "sessions": [["node": "n", "device": "d", "session_id": "0123456789abcdef", "case": "add", "phase": "closed"], ["bad": 1]], "orders": [["id": "1", "node": "n", "device": "d", "op": "start"]]])
        XCTAssertTrue(board.enabled)
        XCTAssertEqual(board.sessions.count, 1); XCTAssertEqual(board.orders.first?.state, "waiting")
        XCTAssertEqual(board.settings, ServiceSettings())
        XCTAssertEqual(ServiceParser.settings(["max_voltage_delta_mv": 300, "reminder_minutes": 30, "reminder_on": "screen"]), ServiceSettings(maxVoltageDeltaMv: 300, reminderMinutes: 30, reminderOn: "screen"))
    }

    func testTheBookKeepsTheHistoryOfEachSerialWithWhereAMovedBatteryCameFrom() {
        let book = ServiceParser.book(["batteries": [["serial": "SYN-7K2", "synthetic": true, "status": "in_transit", "events": [["kind": "moved", "at_ms": 5, "from_node": "solar-2", "from_device": "battery-9", "session_id": "00112233445566ff"]]], ["status": "x"]]])
        XCTAssertEqual(book.count, 1)
        XCTAssertEqual(book[0].status, "in_transit"); XCTAssertTrue(book[0].synthetic)
        XCTAssertEqual(book[0].events[0].fromNode, "solar-2"); XCTAssertEqual(book[0].events[0].sessionId, "00112233445566ff")
        XCTAssertEqual(ServiceRules.searchBook(book, "transit").count, 1)
        XCTAssertEqual(ServiceRules.searchBook(book, "nothing like it").count, 0)
        XCTAssertEqual(ServiceRules.searchBook(book, "  ").count, 1)
    }

    func testTheSerialsInUseAreThoseOfTheGroupsAndOfTheBookExceptARetiredOne() {
        let book = ServiceParser.book(["batteries": [["serial": "B1", "status": "installed"], ["serial": "B2", "status": "retired"], ["serial": "B3", "status": "in_service"]]])
        XCTAssertEqual(ServiceRules.serialsInUse(groups: [group(["S1", nil])], book: book), ["S1", "B1", "B3"])
        XCTAssertEqual(ServiceRules.serialsInUse(groups: [group(["S1"])], book: book, except: "b1"), ["S1", "B3"])
    }

    // MARK: the orders the phone gives

    func testAStartOrderCarriesWhatTheServerNeedsAndNothingMore() throws {
        let order = try ServiceOrders.start(node: "solar-1", device: "battery-1", caseName: "short", expectedMinutes: 90, serial: "S4", brand: "pylontech", position: 4)
        XCTAssertEqual(order["op"] as? String, "start"); XCTAssertEqual(order["case"] as? String, "short"); XCTAssertEqual(order["expected_minutes"] as? Int, 90)
        XCTAssertEqual(order["origin"] as? String, "phone"); XCTAssertEqual(order["position"] as? Int, 4)
        XCTAssertEqual((order["battery"] as? JSON)?["serial"] as? String, "S4"); XCTAssertEqual((order["battery"] as? JSON)?["brand"] as? String, "pylontech")
        XCTAssertNil(order["session_id"]); XCTAssertNil(order["link_session_id"])
        let add = try ServiceOrders.start(node: "n", device: "d", caseName: "add", expectedMinutes: 10, serial: nil, brand: nil, position: nil)
        XCTAssertNil(add["battery"])
        let synthetic = try ServiceOrders.start(node: "n", device: "d", caseName: "long", expectedMinutes: 10, serial: "SYN-7K2", brand: "unknown", position: 2, bridge: true)
        XCTAssertEqual((synthetic["battery"] as? JSON)?["synthetic"] as? Bool, true); XCTAssertNil((synthetic["battery"] as? JSON)?["brand"]); XCTAssertEqual(synthetic["bridge"] as? Bool, true)
    }

    func testAnOrderThatDoesNotFitTheContractIsNotMade() {
        XCTAssertThrowsError(try ServiceOrders.start(node: "n", device: "d", caseName: "nope", expectedMinutes: 10, serial: nil, brand: nil, position: nil))
        XCTAssertThrowsError(try ServiceOrders.start(node: "n", device: "d", caseName: "short", expectedMinutes: 0, serial: "S1", brand: nil, position: 1))
        XCTAssertThrowsError(try ServiceOrders.start(node: "n", device: "d", caseName: "short", expectedMinutes: 43201, serial: "S1", brand: nil, position: 1))
        XCTAssertThrowsError(try ServiceOrders.start(node: "n", device: "d", caseName: "short", expectedMinutes: 10, serial: "a b", brand: nil, position: 1))
        XCTAssertThrowsError(try ServiceOrders.start(node: "n", device: "d", caseName: "short", expectedMinutes: 10, serial: "S1", brand: "Bad Brand", position: 1))
        XCTAssertThrowsError(try ServiceOrders.start(node: "n", device: "d", caseName: "short", expectedMinutes: 10, serial: "S1", brand: nil, position: 1, link: "00112233445566ff"))   // a link goes only with a move
        XCTAssertThrowsError(try ServiceOrders.start(node: "n", device: "d", caseName: "move_in", expectedMinutes: 10, serial: "S1", brand: nil, position: 1))   // a move in names its move out
        XCTAssertThrowsError(try ServiceOrders.start(node: "n", device: "d", caseName: "move_in", expectedMinutes: 10, serial: "S1", brand: nil, position: 1, link: "not-hex"))
        XCTAssertThrowsError(try ServiceOrders.step(node: "n", device: "d", sessionId: "0123456789abcdef", to: "closed"))
        XCTAssertThrowsError(try ServiceOrders.extend(node: "n", device: "d", sessionId: "0123456789abcdef", minutes: 0))
        XCTAssertThrowsError(try ServiceOrders.answer(node: "n", device: "d", sessionId: "0123456789abcdef", answer: "nonsense"))
    }

    func testTheNewBatteryGoesWithTheSerialOfItsStickerAndSaysSo() throws {
        XCTAssertThrowsError(try ServiceOrders.answer(node: "n", device: "d", sessionId: "0123456789abcdef", answer: "new_battery"))   // never without a read sticker
        XCTAssertThrowsError(try ServiceOrders.answer(node: "n", device: "d", sessionId: "0123456789abcdef", answer: "new_battery", scanned: .other))
        let order = try ServiceOrders.answer(node: "n", device: "d", sessionId: "0123456789abcdef", answer: "new_battery", scanned: .battery(brand: "pylontech", serial: "NEW1"))
        XCTAssertEqual(order["serial"] as? String, "NEW1"); XCTAssertEqual(order["serial_source"] as? String, "qr")
        let plainAnswer = try ServiceOrders.answer(node: "n", device: "d", sessionId: "0123456789abcdef", answer: "check_cable")
        XCTAssertNil(plainAnswer["serial"]); XCTAssertNil(plainAnswer["serial_source"])
        XCTAssertEqual(ServiceOrders.close(node: "n", device: "d", sessionId: "0123456789abcdef")["op"] as? String, "close")
        XCTAssertEqual(ServiceOrders.cancel(node: "n", device: "d", sessionId: "0123456789abcdef")["op"] as? String, "cancel")
        XCTAssertEqual(try ServiceOrders.extend(node: "n", device: "d", sessionId: "0123456789abcdef", minutes: 30)["add_minutes"] as? Int, 30)
    }

    // MARK: moving a battery: two linked sessions

    private func movedOut(_ over: JSON = [:]) -> ServiceSession {
        var json: JSON = ["case": "move_out", "phase": "closed", "outcome": "moved_out", "battery": "S4", "brand": "pylontech", "link_warning": "no_partner", "session_id": "00112233445566ff"]
        for (key, value) in over { json[key] = value }
        return session(json)
    }

    func testABatteryThatLeftAndNobodyTookInIsPendingAndTheOthersAreNot() {
        let pending = ServiceMoves.pending([movedOut(), movedOut(["session_id": "aaaaaaaaaaaaaaaa", "link_warning": "partner_cancelled"]), movedOut(["session_id": "bbbbbbbbbbbbbbbb", "link_warning": "partner_open"]),
                                            movedOut(["session_id": "cccccccccccccccc", "phase": "cancelled", "outcome": NSNull()]), session(["case": "short", "phase": "closed", "outcome": "reinstated"])])
        XCTAssertEqual(pending.map { $0.outSessionId }, ["00112233445566ff", "aaaaaaaaaaaaaaaa"])
        XCTAssertEqual(pending[0].serial, "S4"); XCTAssertEqual(pending[0].fromNode, "solar-1"); XCTAssertEqual(pending[1].warning, "partner_cancelled")
    }

    func testTheTwoOpenHalvesOfAMoveAreFoundByTheirLink() {
        let out = session(["case": "move_out", "phase": "removed", "session_id": "00112233445566ff"])
        let into = session(["case": "move_in", "device": "battery-2", "phase": "preparing", "session_id": "99887766554433ff", "link_session_id": "00112233445566ff"])
        let halves = ServiceMoves.halves([out, into])
        XCTAssertEqual(halves.count, 1)
        XCTAssertEqual(halves[0].into?.sessionId, "99887766554433ff")
        XCTAssertNil(ServiceMoves.halves([out])[0].into)
    }

    func testTheFreeAddressesStartAfterTheLastModule() {
        XCTAssertEqual(Array(ServiceMoves.freeAddresses(group(["a", "b", nil, "d"])).prefix(3)), [5, 6, 7])
        XCTAssertEqual(ServiceMoves.freeAddresses(group(["a", "b", "c", "d"])).count, 12)
        XCTAssertEqual(ServiceMoves.freeAddresses(group(Array(repeating: "x", count: 16))), [])
    }

    func testABatteryIsPutInOnlyWhenItsOwnStickerIsRead() throws {
        let move = ServiceMoves.pending([movedOut()])[0]
        XCTAssertEqual(ServiceMoves.inReady(move, nil).reason, "no_scan")
        XCTAssertEqual(ServiceMoves.inReady(move, .other).reason, "not_battery")
        XCTAssertEqual(ServiceMoves.inReady(move, .battery(brand: "pylontech", serial: "S9")).reason, "other_battery")
        let right = Scanned.battery(brand: "pylontech", serial: "s4")
        XCTAssertTrue(ServiceMoves.inReady(move, right).ok)
        XCTAssertNil(ServiceMoves.moveInOrder(move, toNode: "solar-1", toDevice: "battery-2", address: 3, minutes: 60, scanned: nil))
        XCTAssertNil(ServiceMoves.moveInOrder(move, toNode: "solar-1", toDevice: "battery-2", address: 17, minutes: 60, scanned: right))
        let order = try XCTUnwrap(ServiceMoves.moveInOrder(move, toNode: "solar-1", toDevice: "battery-2", address: 3, minutes: 60, scanned: right))
        XCTAssertEqual(order["case"] as? String, "move_in"); XCTAssertEqual(order["link_session_id"] as? String, "00112233445566ff")
        XCTAssertEqual(order["position"] as? Int, 3); XCTAssertEqual(order["device"] as? String, "battery-2"); XCTAssertEqual((order["battery"] as? JSON)?["serial"] as? String, "S4")
    }

    // MARK: what the watch is told

    private func board(_ sessions: [ServiceSession], orders: [ServiceOrder] = []) -> ServiceBoard { ServiceBoard(enabled: true, settings: ServiceSettings(), sessions: sessions, orders: orders) }

    func testTheMakeOfTheBatteryIsNamedInTheTextOfTheWarningWhenTheServerSaysIt() {
        let t = plain("en")
        let withBrand = session(["battery": ["serial": "S4", "brand": "pylontech"] as JSON])
        XCTAssertEqual(withBrand.batteryBrand, "pylontech")
        XCTAssertTrue(ServiceWatch.opened(withBrand, t).text.contains("solar-1/battery-1 (Pylontech)"))
        XCTAssertFalse(ServiceWatch.opened(session(), t).text.contains("("))
        XCTAssertFalse(ServiceWatch.opened(session(["battery": ["serial": "S4", "brand": "unknown"] as JSON]), t).text.contains("("))
        let asked = ServiceWatch.question(session(["phase": "awaiting_answer", "question": "serial_new", "battery": ["serial": "S4", "brand": "turbo-energy"] as JSON]), t)
        XCTAssertTrue(asked.text.contains("(Turbo Energy)")); XCTAssertLessThanOrEqual(asked.text.count, WatchRelay.textMax)
        XCTAssertEqual(ServiceWatch.brandName("pylontech"), "Pylontech"); XCTAssertEqual(ServiceWatch.brandName("turbo-energy"), "Turbo Energy"); XCTAssertEqual(ServiceWatch.brandName("ant"), "Ant")
        XCTAssertNil(ServiceWatch.brandName(nil)); XCTAssertNil(ServiceWatch.brandName("")); XCTAssertNil(ServiceWatch.brandName("unknown")); XCTAssertNil(ServiceWatch.brandName("--"))
    }

    func testTheFirstReadingOnlyLearnsAndEveryNewEventIsToldOnce() {
        let tracker = ServiceWatchTracker(), t = plain("en")
        XCTAssertEqual(tracker.update(board([session()]), t), [])   // open before: nothing is announced
        XCTAssertEqual(tracker.update(board([session()]), t), [])
        let opened = tracker.update(board([session(), session(["session_id": "fedcba9876543210", "device": "battery-2"])]), t)
        XCTAssertEqual(opened.map { $0.kind }, ["opened"])
        XCTAssertEqual(opened[0].alertId, "svc-open-fedcba9876543210"); XCTAssertEqual(opened[0].severity, "info")
        let asked = tracker.update(board([session(["phase": "awaiting_answer", "question": "serial_new"]), session(["session_id": "fedcba9876543210", "device": "battery-2"])]), t)
        XCTAssertEqual(asked.map { $0.kind }, ["new_battery"])
        XCTAssertEqual(asked[0].severity, "warning"); XCTAssertEqual(asked[0].ttlSeconds, 600)
        XCTAssertEqual(tracker.update(board([session(["phase": "awaiting_answer", "question": "serial_new"]), session(["session_id": "fedcba9876543210", "device": "battery-2"])]), t), [])
        let answered = tracker.update(board([session(["phase": "verifying"]), session(["session_id": "fedcba9876543210", "device": "battery-2"])]), t)
        XCTAssertEqual(answered.map { $0.kind }, ["clear"]); XCTAssertEqual(answered[0].clears, ["svc-q-0123456789abcdef"])
        let closed = tracker.update(board([session(["phase": "closed", "outcome": "reinstated"]), session(["session_id": "fedcba9876543210", "device": "battery-2"])]), t)
        XCTAssertEqual(closed.map { $0.kind }, ["closed"]); XCTAssertEqual(closed[0].clears.count, 2)
    }

    func testACutInTheGroupTheTimeTheVoltageAndABatteryInTransitAreToldWhenTheyHappen() {
        let tracker = ServiceWatchTracker(), t = plain("en")
        _ = tracker.update(board([session(["phase": "removed"])]), t)
        XCTAssertEqual(tracker.update(board([session(["phase": "removed", "group_data": "partial", "blind_from": 4])]), t).map { $0.kind }, ["group_cut"])
        XCTAssertEqual(tracker.update(board([session(["phase": "removed", "group_data": "partial", "blind_from": 4, "overdue": true])]), t).map { $0.kind }, ["overdue"])
        XCTAssertEqual(tracker.update(board([session(["phase": "verifying", "group_data": "reading", "overdue": true, "voltage_over": true, "voltage_delta_mv": 700])]), t).map { $0.kind }, ["discrepancy", "clear"])
        let left = tracker.update(board([movedOut(["session_id": "0123456789abcdef"])]), t)
        XCTAssertEqual(left.map { $0.kind }, ["closed", "in_transit"])
    }

    func testAnOrderTheNodeRefusedIsToldOnceAndNeverShowsTheOrdersThatWereThereBefore() {
        let tracker = ServiceWatchTracker(), t = plain("en")
        let old = ServiceOrder(id: "o1", node: "solar-1", device: "battery-1", op: "start", sessionId: "", state: "refused", refusal: "busy", busyBy: nil, atMs: 1, by: "ana")
        XCTAssertEqual(tracker.update(board([], orders: [old]), t), [])
        let fresh = ServiceOrder(id: "o2", node: "solar-1", device: "battery-1", op: "start", sessionId: "", state: "no_answer", refusal: nil, busyBy: nil, atMs: 2, by: "ana")
        let told = tracker.update(board([], orders: [old, fresh]), t)
        XCTAssertEqual(told.map { $0.kind }, ["error"]); XCTAssertEqual(told[0].alertId, "svc-err-o2")
        XCTAssertEqual(tracker.update(board([], orders: [old, fresh]), t), [])
        tracker.reset()
        XCTAssertEqual(tracker.update(board([session()]), t), [])
    }

    func testTheMessagesToTheWatchNeverAskForAConfirmationAndStayWithinTheLimits() throws {
        let tracker = ServiceWatchTracker(), t = plain("en")
        _ = tracker.update(board([]), t)
        let event = try XCTUnwrap(tracker.update(board([session()]), t).first)
        let messages = WatchRelay.serviceMessages(event)
        XCTAssertEqual(messages.count, 1)
        let json = try JSONSerialization.jsonObject(with: Data(messages[0].utf8)) as? JSON ?? [:]
        XCTAssertEqual(json["type"] as? String, "alert"); XCTAssertEqual(json["needsAck"] as? Bool, false)
        XCTAssertTrue((json["alertId"] as? String ?? "").hasPrefix("svc-")); XCTAssertTrue(WatchRelay.validId(json["alertId"] as? String ?? ""))
        XCTAssertLessThanOrEqual((json["title"] as? String ?? "").count, WatchRelay.titleMax); XCTAssertLessThanOrEqual((json["text"] as? String ?? "").count, WatchRelay.textMax)
        let clear = WatchRelay.serviceMessages(ServiceWatch.clearOf("svc-q-0123456789abcdef"))
        XCTAssertEqual(clear.count, 1)
        XCTAssertTrue(clear[0].contains("alert_clear"))
    }

    func testACutInTheChainIsTheStrongestEventAndIsNeverConfirmedFromTheWatch() throws {
        let notice = AlarmNotice(id: 41, title: "ALARMA", text: "Cut in the chain", severity: "warning", kind: "solar", alarmId: "al-9", code: "solar_chain_cut")
        XCTAssertEqual(WatchRelay.alertId(of: notice), "svc-cut-n41")
        let json = try JSONSerialization.jsonObject(with: Data(WatchRelay.alertMessage(notice)!.utf8)) as? JSON ?? [:]
        XCTAssertEqual(json["severity"] as? String, "critical"); XCTAssertEqual(json["needsAck"] as? Bool, false); XCTAssertEqual(json["ttlSeconds"] as? Int, 600)
        XCTAssertEqual(WatchRelay.messages(for: notice, enabled: true).count, 2)
        XCTAssertNil(WatchRelay.alarmToAcknowledge(enabled: true, text: "{\"type\":\"alert_ack\",\"protocolVersion\":1,\"alertId\":\"svc-cut-n41\"}"))
        let other = AlarmNotice(id: 42, title: "ALARMA", text: "Low battery", severity: "warning", kind: "solar", alarmId: "al-10", code: "solar_battery_low")
        XCTAssertEqual(WatchRelay.alertId(of: other), "al-10")
        XCTAssertEqual((try JSONSerialization.jsonObject(with: Data(WatchRelay.alertMessage(other)!.utf8)) as? JSON)?["needsAck"] as? Bool, true)
    }

    // MARK: the words

    func testEveryPhraseOfTheModeIsToldInTheLanguagesOfTheApp() {
        let t = plain("es")
        for name in ServicePhases.allCases { XCTAssertFalse(BatteryServiceText.caseName(name, t).isEmpty); XCTAssertFalse(BatteryServiceText.caseHelp(name, t).isEmpty) }
        for phase in ServicePhases.all { XCTAssertFalse(BatteryServiceText.phaseName(phase, t).isEmpty) }
        for phase in ServicePhases.all.dropLast(2) { XCTAssertFalse(BatteryServiceText.instruction(phase, t).isEmpty, phase) }
        for target in ServicePhases.stepTargets { XCTAssertFalse(BatteryServiceText.stepName(target, t).isEmpty) }
        for (question, answers) in ServicePhases.questionAnswers {
            XCTAssertFalse(BatteryServiceText.question(question, t).isEmpty)
            for answer in answers { XCTAssertFalse(BatteryServiceText.answerName(answer, t).isEmpty) }
        }
        for outcome in ["reinstated", "retired", "replaced", "added", "moved_out", "moved_in"] { XCTAssertFalse(BatteryServiceText.outcomeName(outcome, t).isEmpty) }
        for warning in ServicePhases.linkWarnings { XCTAssertFalse(BatteryServiceText.link(warning, t).isEmpty) }
        XCTAssertEqual(BatteryServiceText.link(nil, t), "")
        XCTAssertNotEqual(BatteryServiceText.refusal("busy", t), BatteryServiceText.refusal("something new", t))
        XCTAssertEqual(BatteryServiceText.errorText(ArmorApiError(message: "x", status: 409, body: "{\"code\":\"busy\"}"), t), BatteryServiceText.refusal("busy", t))
    }
}
