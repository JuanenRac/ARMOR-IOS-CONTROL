// ARMOR-IOS-CONTROL - Battery service mode: a group of batteries is put in service while a module is taken away for a while, for good, replaced, added or moved to another group, so that the group
// that stops reporting is not taken for broken. The person opens a session for a group (choosing the module from the list or by the sticker on it, read with the camera of the phone), follows the
// phases step by step (switch the group off, take the module out, change the cables, switch it on, check), answers the questions of the node, registers a new battery only by reading its sticker
// and reads the book of batteries by serial number. Nothing is ever sent to a battery. The same screen as the Android app. See ARMOR-SERVER src/battery_service.ts.
// Written without a Mac: not built or seen on a device yet.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>. GPL-3.0-or-later.
import SwiftUI
import ArmorCore

/// Carries the answer out of the closure an order runs in.
private final class ServiceAnswer: @unchecked Sendable { var order: ServiceOrder? }
/// The body of an order, made by ServiceOrders, to be carried into a closure.
private final class OrderBody: @unchecked Sendable { let value: JSON; init(_ value: JSON) { self.value = value } }

/// What the camera is asked to read: whatever it reads goes to the handler as text.
private struct ScanRequest: Identifiable {
    let id = UUID()
    let handler: (String) -> Void
}

@MainActor
final class BatteryServiceScreenState: ObservableObject {
    @Published var board: ServiceBoard?
    @Published var book: [BookEntry]?
    @Published var groups: [ServiceGroup] = []
    @Published var loaded = false
    @Published var busy = false
    @Published var message: String?
    @Published var lastOrder: ServiceOrder?
    /// When the reminder of a session was put away (milliseconds since 1970), so that it comes back after the time of the settings.
    @Published var dismissed: [String: Int] = [:]

    /// The sessions and the orders, the book of batteries and the groups; a server that has no such route leaves the screen with its message.
    func load(model: AppModel) async {
        guard let origin = model.activeOrigin else { return }
        let api = model.controller.api
        do {
            let value = try await api.serviceBoard(origin)
            board = value
            model.onServiceBoard(value)
        } catch { board = nil; message = BatteryServiceText.errorText(error, model.translator) }
        book = try? await api.batteryBook(origin)
        if let solar = try? await api.solar(origin) { groups = ServiceRules.groups(solar) }
        loaded = true
    }

    /// The same while the screen is open: a failure is ignored and the next pass tries again.
    func poll(model: AppModel, withGroups: Bool) async {
        guard let origin = model.activeOrigin else { return }
        let api = model.controller.api
        if let value = try? await api.serviceBoard(origin) { board = value; model.onServiceBoard(value) }
        if withGroups, let solar = try? await api.solar(origin) { groups = ServiceRules.groups(solar) }
    }

    /// Asks again until the screen goes away (the task is cancelled with it): the sessions every few seconds and the equipment every second pass.
    func watch(model: AppModel) async {
        await load(model: model)
        let seconds = ScreenPolling.bundled().serviceSeconds
        var pass = 0
        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            if Task.isCancelled { break }
            pass += 1
            await poll(model: model, withGroups: pass % 2 == 0)
        }
    }

    /// Gives one order of the service mode. A read of the answer goes straight; if the server asks for a new proof of identity the same order goes behind the sheet of the proof and the lock of the
    /// phone, like the other critical actions. A refusal of the server is told in the words of this screen.
    func give(model: AppModel, _ body: JSON) async {
        guard let origin = model.activeOrigin else { return }
        busy = true; message = nil
        defer { busy = false }
        let api = model.controller.api
        let translator = model.translator
        do {
            lastOrder = try await api.serviceOrder(origin, body: body)
        } catch let error as ArmorApiError where error.isElevationRequired {
            let answer = ServiceAnswer()
            let carried = OrderBody(body)
            await model.order(waiting: model.tr("Dar una orden del modo de servicio")) { asker in
                do {
                    try await model.controller.guarded(reason: translator.tr("Modo mantenimiento de baterías"), needs: CapabilityAction.operate, asker: asker) { origin in
                        answer.order = try await api.serviceOrder(origin, body: carried.value)
                    }
                } catch let error as ArmorApiError { self.message = BatteryServiceText.errorText(error, translator) }
            }
            if let order = answer.order { lastOrder = order }
        } catch { message = BatteryServiceText.errorText(error, translator); return }
        await poll(model: model, withGroups: false)
    }
}

struct BatteryServiceView: View {
    @EnvironmentObject var model: AppModel
    @StateObject private var screen = BatteryServiceScreenState()
    @State private var scan: ScanRequest?
    @State private var now = Date()

    private var isAdmin: Bool { model.state.facts.isAdmin }
    private var canOperate: Bool { model.state.facts.can(CapabilityAction.operate) }

    var body: some View {
        let board = screen.board
        let running = board?.sessions.filter { $0.isOpen } ?? []
        let ended = board?.sessions.filter { !$0.isOpen } ?? []
        let inUse = ServiceRules.serialsInUse(groups: screen.groups, book: screen.book ?? [])
        List {
            Section {
                Text(model.tr("Se avisa de qué batería se va a quitar, cambiar o añadir en un grupo, para que el sistema no lo tome por una avería. Nunca se manda nada a la batería."))
                    .font(.footnote).foregroundColor(Theme.muted)
                if !isAdmin && !canOperate { Text(model.tr("Solo un administrador o un operador puede usar esta pantalla.")).foregroundColor(Theme.danger) }
                else if board == nil && screen.loaded { Text(model.tr("No se pudo leer el modo mantenimiento del servidor.")).foregroundColor(Theme.danger) }
                else if let board, !board.enabled { Text(model.tr("El modo mantenimiento está apagado: en el servidor, o en el nodo.")).foregroundColor(Theme.danger) }
                if let message = screen.message { Text(message).font(.footnote).foregroundColor(Theme.danger) }
                if let order = screen.lastOrder {
                    Text(BatteryServiceText.orderState(order, model.translator)).font(.footnote).foregroundColor(order.state == "refused" || order.state == "no_answer" ? Theme.danger : Theme.muted)
                }
            }.listRowBackground(Theme.surface)
            if (isAdmin || canOperate), let board, board.enabled {
                ForEach(running) { session in reminder(session, board.settings) }
                let pending = ServiceMoves.pending(board.sessions)
                if !pending.isEmpty { PendingMovesSection(screen: screen, moves: pending, scan: ask) }
                ForEach(running) { session in
                    SessionSection(screen: screen, session: session, group: screen.groups.first { $0.key == session.key }, isAdmin: isAdmin, inUse: inUse, scan: ask)
                }
                if running.isEmpty { Section { Text(model.tr("No hay ningún mantenimiento abierto.")).font(.footnote).foregroundColor(Theme.muted) }.listRowBackground(Theme.surface) }
                StartSection(screen: screen, groups: screen.groups.filter { group in !running.contains { $0.key == group.key } }, isAdmin: isAdmin, scan: ask)
                if !ended.isEmpty {
                    Section(header: Text(model.tr("Terminados"))) {
                        ForEach(ended.prefix(10)) { item in
                            Text("\(item.node)/\(item.device) · \(BatteryServiceText.caseName(item.caseName, model.translator)) · " + (item.phase == "cancelled" ? BatteryServiceText.phaseName("cancelled", model.translator) : BatteryServiceText.outcomeName(item.outcome, model.translator)))
                                .font(.footnote)
                        }
                    }.listRowBackground(Theme.surface)
                }
                BookSection(book: screen.book)
            }
        }
        .scrollContentBackground(.hidden).background(Theme.background)
        .navigationTitle(model.tr("Modo mantenimiento de baterías"))
        .task { await screen.watch(model: model) }
        .task { while !Task.isCancelled { now = Date(); try? await Task.sleep(nanoseconds: 30_000_000_000) } }
        .refreshable { await screen.load(model: model) }
        .sheet(item: $scan) { request in
            NavigationStack {
                QRScannerView(onCode: { code in scan = nil; request.handler(code) },
                              onFail: { scan = nil; screen.message = model.tr("No se pudo abrir el lector de códigos en este teléfono.") })
                    .ignoresSafeArea()
                    .navigationTitle(model.tr("Leer el QR")).navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement: .cancellationAction) { Button(model.tr("Cancelar")) { scan = nil } } }
            }
        }
    }

    /// Opens the camera; what it reads goes to `handler`.
    private func ask(_ handler: @escaping (String) -> Void) { scan = ScanRequest(handler: handler) }

    /// The reminder of a session that went over its time: on the screen only, once an hour; never an alarm or a notification of the phone.
    @ViewBuilder private func reminder(_ session: ServiceSession, _ settings: ServiceSettings) -> some View {
        let nowMs = Int(now.timeIntervalSince1970 * 1000)
        if ServiceRules.reminderDue(session, nowMs: nowMs, lastShownMs: screen.dismissed[session.sessionId], reminderMinutes: settings.reminderMinutes) {
            Section {
                Text(model.trf("Recordatorio: el grupo %s/%s sigue en mantenimiento y se pasó del tiempo previsto.", session.node, session.device)).foregroundColor(Theme.amber).font(.subheadline.weight(.semibold))
                Button(model.tr("Entendido, recuérdamelo en una hora")) { screen.dismissed[session.sessionId] = Int(Date().timeIntervalSince1970 * 1000) }
            }.listRowBackground(Theme.surface)
        }
    }
}

/// One open session: where it stands, what to do now, the warnings, the two stickers of a removal, the question of the node and the steps.
private struct SessionSection: View {
    @EnvironmentObject var model: AppModel
    @ObservedObject var screen: BatteryServiceScreenState
    let session: ServiceSession
    let group: ServiceGroup?
    let isAdmin: Bool
    let inUse: Set<String>
    let scan: (@escaping (String) -> Void) -> Void
    @State private var slot: Scanned?
    @State private var battery: Scanned?
    @State private var newScan: Scanned?

    private var effect: ChainEffect? { group.flatMap { group in session.position.map { ServiceRules.chainEffect(group, position: $0, caseName: session.caseName) } } }

    var body: some View {
        let t = model.translator
        Section(header: Text("\(session.node) / \(session.device) · \(BatteryServiceText.caseName(session.caseName, t))")) {
            statusRows()
            noticeRows()
            beforeRows()
            instructionRows()
            if session.phase == "group_off" || session.phase == "removed" { stickers() }
            serialRows()
            if session.question != "none" { questionBlock() }
            stepButtons()
        }.listRowBackground(Theme.surface)
    }

    /// Where the session stands: the phase, who opened it, the time and the progress along the path of its case.
    @ViewBuilder private func statusRows() -> some View {
        let t = model.translator
        let progress = ServicePhases.progress(caseName: session.caseName, phase: session.phase)
        let planned: String = session.expectedS.map { " / " + ServiceRules.durationText($0) } ?? ""
        let clock: String = ServiceRules.durationText(session.elapsedS) + planned
        let who: String = session.by.map { " · " + model.trf("de %s", $0) } ?? ""
        let head: String = BatteryServiceText.phaseName(session.phase, t) + who
        Text(head + " · " + clock).font(.subheadline.weight(.semibold)).foregroundColor(Theme.accent)
        ProgressView(value: Double(progress.index + 1) / Double(max(progress.total, 1)))
        Text(model.trf("Paso %s de %s", progress.index + 1, progress.total)).font(.caption).foregroundColor(Theme.muted)
    }

    /// What the group is doing because of the maintenance (not a fault), the time, the link of a move, the serials seen twice and a session the node opened without the server.
    @ViewBuilder private func noticeRows() -> some View {
        let t = model.translator
        if session.groupData == "none" {
            Text(model.tr("Grupo sin datos por mantenimiento: no es una avería.")).font(.footnote).foregroundColor(Theme.amber)
        } else if session.groupData == "partial" {
            Text(model.trf("Cadena cortada: se leen las baterías hasta la %s. Las demás están sin datos por mantenimiento.", max((session.blindFrom ?? effect?.blindFrom ?? 1) - 1, 0))).font(.footnote).foregroundColor(Theme.amber)
        }
        if session.overdue { Text(model.tr("Se pasó el tiempo previsto.") + (session.overdueS.map { " " + model.trf("(%s de más)", ServiceRules.durationText($0)) } ?? "")).font(.footnote).foregroundColor(Theme.danger) }
        if let warning = session.linkWarning, warning != "no_partner" { Text(BatteryServiceText.link(warning, t)).font(.caption).foregroundColor(Theme.muted) }
        if !session.serialConflict.isEmpty { Text(model.trf("Series repetidas: %s", session.serialConflict.joined(separator: ", "))).font(.footnote).foregroundColor(Theme.danger) }
        if session.reconciled { Text(model.tr("Esta sesión se abrió o cerró en el nodo sin el servidor: se reconcilió al volver.")).font(.caption).foregroundColor(Theme.muted) }
    }

    /// What the assistant tells before the first step.
    @ViewBuilder private func beforeRows() -> some View {
        let t = model.translator
        let warnings = session.warnings.isEmpty ? (effect?.warnings ?? []) : session.warnings
        if session.phase == "preparing" && !warnings.isEmpty {
            Text(model.tr("Antes de empezar")).font(.subheadline.weight(.bold))
            ForEach(warnings, id: \.self) { code in Text("• " + BatteryServiceText.warning(code, t)).font(.footnote) }
            if let effect, let from = effect.blindFrom { Text("• " + model.trf("Dejarán de leerse las baterías %s a %s (%s).", from, effect.blindTo ?? from, effect.blindCount)).font(.footnote) }
        }
    }

    /// What to do in this phase, and the guide of the change of the master.
    @ViewBuilder private func instructionRows() -> some View {
        let instruction = BatteryServiceText.instruction(session.phase, model.translator)
        if !instruction.isEmpty { Text(instruction).font(.subheadline) }
        if let group, let position = session.position, group.master == position, session.phase == "removed" || session.phase == "rewired" {
            Text(model.tr("Si quitas la maestra:")).font(.subheadline.weight(.bold))
            Text("1. " + model.tr("Elige cuál pasa a ser la maestra (la primera de la cadena).")).font(.footnote)
            Text("2. " + model.tr("Mueve el cable de comunicación del nodo a esa batería.")).font(.footnote)
            Text("3. " + model.tr("Apaga y enciende el grupo: las direcciones se reasignan.")).font(.footnote)
            Text("4. " + model.tr("Espera a que el grupo informe: se comprueba por número de serie, no por posición.")).font(.footnote)
        }
    }

    /// The difference of voltage and the serials the node expected against the ones it sees.
    @ViewBuilder private func serialRows() -> some View {
        if let delta = session.voltageDeltaMv {
            Text(model.trf("Diferencia de tensión con el grupo: %s mV", delta)).font(.footnote).foregroundColor(session.voltageOver || session.question == "voltage_mismatch" ? Theme.danger : Theme.muted)
        }
        if !session.modulesExpected.isEmpty || !session.modulesSeen.isEmpty {
            Text(model.tr("Series esperadas y vistas")).font(.subheadline.weight(.bold))
            ForEach(0..<max(session.modulesExpected.count, session.modulesSeen.count), id: \.self) { index in
                let want = index < session.modulesExpected.count ? session.modulesExpected[index] : nil
                let saw = session.modulesSeen.first { $0.n == index + 1 }?.serial ?? (index < session.modulesSeen.count ? session.modulesSeen[index].serial : nil)
                let row = "\(index + 1): \(want ?? "–") → \(saw ?? "–")"
                Text(row).font(.system(size: 12, design: .monospaced)).foregroundColor(want != nil && saw != nil && want != saw ? Theme.danger : Theme.muted)
            }
        }
    }

    /// The two stickers of a removal (optional): the slot and the battery, each read once; what does not match is told, nothing is blocked.
    @ViewBuilder private func stickers() -> some View {
        let t = model.translator
        Text(model.tr("Comprobar las dos pegatinas (opcional)")).font(.subheadline.weight(.semibold))
        HStack {
            Button(model.tr("Leer el hueco")) { scan { text in if case .slot = ServiceCodes.classify(text) { slot = ServiceCodes.classify(text) } } }.buttonStyle(.bordered)
            Button(model.tr("Leer la batería")) { scan { text in if case .battery = ServiceCodes.classify(text) { battery = ServiceCodes.classify(text) } } }.buttonStyle(.bordered)
        }
        if case let .slot(node, device, position)? = slot { Text(model.trf("Hueco leído: %s / %s, posición %s", node, device, position)).font(.caption).foregroundColor(Theme.muted) }
        if case let .battery(brand, serial)? = battery { Text(model.trf("Batería leída: %s · %s", brand, serial)).font(.caption).foregroundColor(Theme.muted) }
        let problems = session.position.map { position in
            ServiceRules.checkRemoval(node: session.node, device: session.device, position: position, serial: session.batterySerial, brand: session.batteryBrand ?? group?.brand, slot: slot, battery: battery)
        } ?? []
        ForEach(problems, id: \.self) { Text(BatteryServiceText.problem($0, t)).font(.footnote).foregroundColor(Theme.danger) }
        if (slot != nil || battery != nil) && problems.isEmpty { Text(model.tr("Las pegatinas coinciden.")).font(.footnote).foregroundColor(Theme.ok) }
    }

    /// The question of the node: what it saw and what may answer it; a new battery only by reading its sticker.
    @ViewBuilder private func questionBlock() -> some View {
        let t = model.translator
        let busy = screen.busy
        let answers = ServiceRules.answersAllowed(session.question, isAdmin: isAdmin)
        let ready = ServiceRules.newBatteryReady(newScan, current: group?.modules.compactMap { $0.serial } ?? [], elsewhere: Array(inUse))
        Text(BatteryServiceText.question(session.question, t)).font(.subheadline.weight(.bold)).foregroundColor(Theme.amber)
        if session.question == "serial_new" {
            Text(model.tr("La batería nueva se da de alta leyendo su código QR con la cámara; no se teclea.")).font(.footnote).foregroundColor(Theme.muted)
            Button(model.tr("Leer el QR de la batería nueva")) { scan { newScan = ServiceCodes.classify($0) } }.buttonStyle(.bordered)
            if case let .battery(brand, serial)? = newScan { Text(model.trf("Batería leída: %s · %s", brand, serial)).font(.caption).foregroundColor(Theme.muted) }
            if newScan != nil && !ready.ok { Text(BatteryServiceText.newBattery(ready.reason, t)).font(.footnote).foregroundColor(Theme.danger) }
        }
        ForEach(answers, id: \.self) { answer in
            Button(BatteryServiceText.answerName(answer, t)) { give { try ServiceOrders.answer(node: session.node, device: session.device, sessionId: session.sessionId, answer: answer, scanned: answer == "new_battery" ? newScan : nil) } }
                .buttonStyle(.bordered).disabled(busy || (answer == "new_battery" && !ready.ok))
        }
    }

    /// The steps the phase allows, the close in the checking phases, more time and the cancel.
    @ViewBuilder private func stepButtons() -> some View {
        let t = model.translator
        let busy = screen.busy
        let wanted = ServicePhases.expectedStep(caseName: session.caseName, phase: session.phase)
        ForEach(ServicePhases.nextSteps(session.phase), id: \.self) { target in
            if target == wanted {
                Button(BatteryServiceText.stepName(target, t)) { give { try ServiceOrders.step(node: session.node, device: session.device, sessionId: session.sessionId, to: target) } }.buttonStyle(.borderedProminent).disabled(busy)
            } else {
                Button(BatteryServiceText.stepName(target, t)) { give { try ServiceOrders.step(node: session.node, device: session.device, sessionId: session.sessionId, to: target) } }.buttonStyle(.bordered).disabled(busy)
            }
        }
        if session.phase == "verifying" || session.phase == "awaiting_answer" {
            Button(model.tr("Cerrar el mantenimiento")) { give { ServiceOrders.close(node: session.node, device: session.device, sessionId: session.sessionId) } }.buttonStyle(.borderedProminent).disabled(busy)
        }
        if session.expectedS != nil {
            HStack {
                ForEach([30, 60], id: \.self) { minutes in
                    Button(model.trf("+%s min", minutes)) { give { try ServiceOrders.extend(node: session.node, device: session.device, sessionId: session.sessionId, minutes: minutes) } }.buttonStyle(.bordered).disabled(busy)
                }
            }
        }
        Button(model.tr("Cancelar"), role: .destructive) { give { ServiceOrders.cancel(node: session.node, device: session.device, sessionId: session.sessionId) } }.disabled(busy)
    }

    private func give(_ build: () throws -> JSON) {
        guard let body = try? build() else { return }
        Task { await screen.give(model: model, body) }
    }
}

/// Opens a session: the group, what is to be done, the time, the battery (from the list or by its sticker) and what the assistant will say.
private struct StartSection: View {
    @EnvironmentObject var model: AppModel
    @ObservedObject var screen: BatteryServiceScreenState
    let groups: [ServiceGroup]
    let isAdmin: Bool
    let scan: (@escaping (String) -> Void) -> Void
    @State private var key = ""
    @State private var caseName = "short"
    @State private var minutes = "60"
    @State private var position = 0
    @State private var bridge = false
    @State private var note = ""

    private var group: ServiceGroup? { groups.first { $0.key == key } ?? groups.first }
    private var module: ServiceModule? { caseName == "add" ? nil : group?.modules.first { $0.n == position } }

    var body: some View {
        Section(header: Text(model.tr("Abrir un mantenimiento"))) {
            Text(model.tr("Un grupo es un puerto de batería de un nodo. Solo puede haber una sesión abierta por grupo.")).font(.footnote).foregroundColor(Theme.muted)
            if groups.isEmpty { Text(model.tr("Ningún grupo de baterías está informando.")).foregroundColor(Theme.muted) }
            else {
                chooseRows()
                moduleRows()
                openRows()
            }
        }.listRowBackground(Theme.surface)
    }

    /// The group, what is to be done and for how long.
    @ViewBuilder private func chooseRows() -> some View {
        let t = model.translator
        Text(model.tr("Grupo")).font(.subheadline.weight(.semibold))
        ForEach(groups) { item in
            choice(group?.key == item.key, item.node + " / " + item.name + (item.example ? " (" + model.tr("ejemplo") + ")" : "")) { key = item.key; position = 0; note = "" }
        }
        Text(model.tr("Qué se va a hacer")).font(.subheadline.weight(.semibold))
        ForEach(ServiceRules.casesFor(isAdmin: isAdmin), id: \.self) { item in choice(caseName == item, BatteryServiceText.caseName(item, t)) { caseName = item; note = "" } }
        Text(BatteryServiceText.caseHelp(caseName, t)).font(.footnote).foregroundColor(Theme.muted)
        TextField(model.tr("Duración prevista (minutos)"), text: $minutes).keyboardType(.numberPad).onChange(of: minutes) { value in minutes = String(value.filter(\.isNumber).prefix(5)) }
    }

    /// The battery of the group the maintenance is about: from the list or by its sticker.
    @ViewBuilder private func moduleRows() -> some View {
        if caseName != "add", let group {
            Text(model.tr("Batería de la que se trata")).font(.subheadline.weight(.semibold))
            ForEach(group.modules, id: \.n) { item in
                choice(position == item.n, "#\(item.n)" + (item.n == group.master ? " (" + model.tr("maestra") + ")" : "") + " · " + (item.serial ?? model.tr("sin serie legible"))) { position = item.n; note = "" }
                    .disabled(item.serial == nil)
            }
            Button(model.tr("Elegir leyendo el QR (batería o hueco)")) { scan { text in pick(text, group) } }.buttonStyle(.bordered)
            if let module, module.serial == nil { Text(model.tr("Esta batería no da número de serie legible: la clave la pone el dueño y va en su pegatina.")).font(.footnote).foregroundColor(Theme.danger) }
            if caseName == "long" || caseName == ServicePhases.moveOut, let module, ServiceRules.chainEffect(group, position: module.n, caseName: caseName).blindFrom != nil, group.master != position {
                Toggle(model.tr("Voy a puentear el cable de comunicación"), isOn: $bridge).font(.footnote)
            }
        }
    }

    /// What the assistant will say, and the button that opens the session.
    @ViewBuilder private func openRows() -> some View {
        let t = model.translator
        let effect = group.flatMap { group in module.map { ServiceRules.chainEffect(group, position: $0.n, caseName: caseName) } }
        let minutesOk = Int(minutes).map { (1...ServicePhases.maxExpectedMinutes).contains($0) } ?? false
        let brandOk = group.map { $0.brand == "unknown" || ServiceRules.brandSendable($0.brand) } ?? false
        let serialOk = module?.serial.map { ServiceRules.serialSendable($0) } ?? false
        let valid = group != nil && minutesOk && (caseName == "add" || (serialOk && brandOk))
        if !note.isEmpty { Text(note).font(.footnote).foregroundColor(Theme.danger) }
        if let effect {
            Text(model.tr("Lo que te dirá el asistente:")).font(.subheadline.weight(.semibold))
            ForEach(effect.warnings, id: \.self) { Text("• " + BatteryServiceText.warning($0, t)).font(.footnote) }
            if let from = effect.blindFrom { Text("• " + model.trf("Dejarán de leerse las baterías %s a %s (%s).", from, effect.blindTo ?? from, effect.blindCount)).font(.footnote) }
        }
        Button(model.tr("Abrir el mantenimiento")) {
            guard let group, let minutesValue = Int(minutes),
                  let body = try? ServiceOrders.start(node: group.node, device: group.device, caseName: caseName, expectedMinutes: minutesValue, serial: module?.serial, brand: group.brand, position: module?.n, bridge: bridge) else { return }
            Task { await screen.give(model: model, body) }
        }.buttonStyle(.borderedProminent).disabled(!valid || screen.busy)
    }

    /// What the camera read while choosing: a battery of this group, or a slot of this group.
    private func pick(_ text: String, _ group: ServiceGroup) {
        switch ServiceCodes.classify(text) {
        case let .battery(_, serial):
            if let found = group.moduleBySerial(serial) { position = found.n; note = "" } else { note = model.tr("Esa batería no está en este grupo.") }
        case let .slot(node, device, slotPosition):
            if node == group.node && device == group.device && group.modules.contains(where: { $0.n == slotPosition }) { position = slotPosition; note = "" } else { note = model.tr("Ese hueco no es de este grupo.") }
        case .other:
            note = model.tr("Ese código no es de una batería ni de un hueco.")
        }
    }

    private func choice(_ selected: Bool, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack { Text(label).foregroundColor(.white).multilineTextAlignment(.leading); Spacer(); if selected { Image(systemName: "checkmark").foregroundColor(Theme.accent) } }
        }
    }
}

/// A battery that left a group and nobody took in yet: it is in transit. The second half of the move is opened in the group it goes to, by reading its sticker again (never typed).
private struct PendingMovesSection: View {
    @EnvironmentObject var model: AppModel
    @ObservedObject var screen: BatteryServiceScreenState
    let moves: [PendingMove]
    let scan: (@escaping (String) -> Void) -> Void
    @State private var chosen = ""
    @State private var destination = ""
    @State private var address = 0
    @State private var minutes = "60"
    @State private var scanned: Scanned?

    private var move: PendingMove { moves.first { $0.outSessionId == chosen } ?? moves[0] }
    private var target: ServiceGroup? { screen.groups.first { $0.key == destination } }

    var body: some View {
        Section(header: Text(model.tr("Baterías en tránsito"))) {
            Text(model.tr("Salieron de un grupo y ninguno las ha recibido. La segunda sesión las pone en el destino; el libro las sigue por su serie.")).font(.footnote).foregroundColor(Theme.muted)
            ForEach(moves) { item in
                choice(move.outSessionId == item.outSessionId, item.serial + " · " + item.fromNode + "/" + item.fromDevice) { chosen = item.outSessionId; scanned = nil }
            }
            Text(BatteryServiceText.link(move.warning, model.translator)).font(.footnote).foregroundColor(Theme.amber)
            destinationRows()
            putInRows()
        }.listRowBackground(Theme.surface)
    }

    /// The group that takes the battery in and the address on its bus.
    @ViewBuilder private func destinationRows() -> some View {
        let free = target.map { ServiceMoves.freeAddresses($0) } ?? []
        Text(model.tr("Grupo de destino")).font(.subheadline.weight(.semibold))
        ForEach(screen.groups.filter { $0.key != "\(move.fromNode)/\(move.fromDevice)" }) { group in
            choice(destination == group.key, group.node + " / " + group.name) { destination = group.key; address = ServiceMoves.freeAddresses(group).first ?? 0 }
        }
        if target != nil {
            Text(model.tr("Dirección en el bus (la de la pegatina del hueco)")).font(.subheadline.weight(.semibold))
            HStack {
                ForEach(Array(free.prefix(8)), id: \.self) { item in
                    if item == address { Button("\(item)") { address = item }.buttonStyle(.borderedProminent) } else { Button("\(item)") { address = item }.buttonStyle(.bordered) }
                }
            }
        }
    }

    /// The time, the sticker of the battery (read, never typed) and the button that opens the second half.
    @ViewBuilder private func putInRows() -> some View {
        let ready = ServiceMoves.inReady(move, scanned)
        let free = target.map { ServiceMoves.freeAddresses($0) } ?? []
        let minutesValue = Int(minutes) ?? 0
        let order: JSON? = (target != nil && free.contains(address) && (1...ServicePhases.maxExpectedMinutes).contains(minutesValue))
            ? target.flatMap { ServiceMoves.moveInOrder(move, toNode: $0.node, toDevice: $0.device, address: address, minutes: minutesValue, scanned: scanned) } : nil
        TextField(model.tr("Duración prevista (minutos)"), text: $minutes).keyboardType(.numberPad).onChange(of: minutes) { value in minutes = String(value.filter(\.isNumber).prefix(5)) }
        Button(model.tr("Leer el QR de la batería")) { scan { scanned = ServiceCodes.classify($0) } }.buttonStyle(.bordered)
        if case let .battery(brand, serial)? = scanned { Text(model.trf("Batería leída: %s · %s", brand, serial)).font(.caption).foregroundColor(Theme.muted) }
        if scanned != nil && !ready.ok { Text(BatteryServiceText.newBattery(ready.reason, model.translator)).font(.footnote).foregroundColor(Theme.danger) }
        Button(model.tr("Abrir la segunda sesión (añadir al destino)")) {
            guard let order else { return }
            Task { await screen.give(model: model, order) }
        }.buttonStyle(.borderedProminent).disabled(order == nil || screen.busy)
    }

    private func choice(_ selected: Bool, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack { Text(label).foregroundColor(.white).multilineTextAlignment(.leading); Spacer(); if selected { Image(systemName: "checkmark").foregroundColor(Theme.accent) } }
        }
    }
}

/// The book of batteries by serial number, with the history of each. A battery that was taken out is never erased.
private struct BookSection: View {
    @EnvironmentObject var model: AppModel
    let book: [BookEntry]?
    @State private var query = ""
    @State private var opened = ""

    var body: some View {
        let t = model.translator
        Section(header: Text(model.tr("Libro de baterías"))) {
            Text(model.tr("Cada batería por su número de serie, con todo su historial. Una batería retirada nunca se borra.")).font(.footnote).foregroundColor(Theme.muted)
            if let book {
                TextField(model.tr("Buscar"), text: $query).textInputAutocapitalization(.never).autocorrectionDisabled().onChange(of: query) { value in query = String(value.prefix(40)) }
                let shown = ServiceRules.searchBook(book, query)
                if shown.isEmpty { Text(model.tr("No hay baterías en el libro.")).font(.footnote).foregroundColor(Theme.muted) }
                ForEach(shown.prefix(60)) { entry in
                    Button { opened = opened == entry.serial ? "" : entry.serial } label: {
                        let makeAndModel: String = [entry.brand, entry.model].compactMap { $0 }.joined(separator: " ")
                        let status: String = BatteryServiceText.statusName(entry.status, t)
                        let line: String = "\(entry.serial) · \(makeAndModel) · \(status)\(place(entry))"
                        Text(line)
                            .font(.footnote).foregroundColor(.white).multilineTextAlignment(.leading)
                    }
                    if opened == entry.serial {
                        if ServiceRules.isSynthetic(entry.serial) { Text(model.tr("Clave del dueño: esta batería no daba serie legible.")).font(.caption).foregroundColor(Theme.muted) }
                        let numbers = [entry.cycles.map { model.trf("%s ciclos", $0) }, entry.healthPercent.map { model.trf("Salud %s %%", $0) }].compactMap { $0 }
                        if !numbers.isEmpty { Text(numbers.joined(separator: " · ")).font(.caption).foregroundColor(Theme.muted) }
                        ForEach(Array(entry.events.reversed().enumerated()), id: \.offset) { _, event in
                            let by: String = event.by.map { " · \($0)" } ?? ""
                            let other: String = event.otherSerial.map { " · \($0)" } ?? ""
                            let why: String = event.reason.map { " · \($0)" } ?? ""
                            let head: String = "\(when(event.atMs)) · \(BatteryServiceText.eventName(event.kind, t))"
                            Text(head + by + other + why)
                                .font(.system(size: 12, design: .monospaced))
                        }
                    }
                }
            } else {
                Text(model.tr("No se pudo leer el libro de baterías.")).foregroundColor(Theme.danger)
            }
        }.listRowBackground(Theme.surface)
    }

    private func place(_ entry: BookEntry) -> String {
        guard let node = entry.node else { return "" }
        return " · \(node)/\(entry.device ?? "?")" + (entry.position.map { " #\($0)" } ?? "")
    }

    /// Time as "2026-12-12 10:30" from milliseconds since 1970.
    private func when(_ ms: Int) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter.string(from: Date(timeIntervalSince1970: Double(ms) / 1000))
    }
}
