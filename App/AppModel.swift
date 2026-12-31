// ARMOR-IOS-CONTROL - the state the screens show. It owns the pieces (server link, vault, lock) and does nothing but call ArmorCore and publish the result.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>. GPL-3.0-or-later.
import Foundation
import Network
import SwiftUI
import UserNotifications
import ArmorCore

enum Screen { case starting, locked, login, main }

struct Toast: Identifiable, Equatable { let id = UUID(); let text: String; let isError: Bool }

@MainActor
final class AppModel: ObservableObject {
    /// The one model of the app: it exists from the launch (see AppDelegate), so a notice answered, a watch or a place heard while the app was closed finds somebody.
    static let shared = AppModel()
    // pieces
    let prefs = PreferencesStore()
    let translator: Translator
    let trust: TrustDelegate
    let pins: PinStore
    let schemes: SchemeMemory
    let vault: SessionVault
    let enrolmentReader: EnrolmentReader
    let lockSettings: LockSettings
    let policy: LockPolicy
    let gate: LockGate
    let controller: ArmorController
    let trustedSettings: TrustedPhoneSettings
    /// The spoken turn of the Assistant: off until the person turns it on in More.
    let spokenTurn: SpokenTurnModel
    private let monitor = NWPathMonitor()
    private var pollTask: Task<Void, Never>?
    /// The channel of small live notices of the server, open while the app is polling, and when the last notice came (the asking slows down while they arrive).
    private var liveChannel: LiveChannel?
    private var lastNoticeAt: Date?
    private var noticeRead = false
    private var failedReads = 0
    private var relocating = false
    /// A secret (the key of the second factor, the recovery codes) is on the screen: the app switcher must not show it.
    var secretsOnScreen = false

    // what the screens show
    @Published var screen: Screen = .starting
    @Published var language: String
    @Published var state = ArmorState()
    @Published var installation: SavedInstallation
    @Published var activeOrigin: String?
    @Published var place: NetworkPlace = .unknown
    @Published var networkAvailable = true
    @Published var problem: ReachProblem?
    @Published var busy = false
    @Published var toast: Toast?
    @Published var lockStatus: LockStatus
    @Published var needsCode: (challenge: String, username: String, password: String?)?
    @Published var voiceAvailable = false
    @Published var tiedToUnlock: Bool
    @Published var pendingElevation: ElevationRequest?
    /// The place the main tabs show, and the camera a notice asked to open (held until the Cameras place takes it).
    @Published var selectedTab = MainTab.status
    @Published var requestedCamera: String?
    /// This phone is a trusted one for the server (off by default): a key that never leaves the phone renews the session by signing a challenge.
    @Published var trustedOn: Bool
    @Published var rememberedUser: String = ""
    // what the person chose about the notices (kept in the preferences of the app)
    @Published var notices = NoticeSettings()
    /// The notice levels of the signed-in person; nil while the server has none.
    @Published var noticeLevels: NoticeLevels?
    @Published var sounds = SoundSettings()
    @Published var voice = VoiceSettings()
    @Published var speaksAlarms = false
    /// The alarms on an Apple Watch (off by default): only the title and the text of a notice the person would see go to a paired watch.
    @Published var watchRelayOn = false
    private var watchSolarAt: TimeInterval?   // the last read or send of the solar view of the watch
    /// What the phone follows of the battery service mode, to tell the watch every event of it.
    let serviceTracker = ServiceWatchTracker()

    /// A screen asks the person to prove who they are again; the model waits for the answer.
    final class ElevationRequest: Identifiable {
        let id = UUID()
        let continuation: CheckedContinuation<(password: String, code: String)?, Never>
        /// What is waiting for the proof, in the words of the person; the sheet says it.
        let order: String
        init(_ continuation: CheckedContinuation<(password: String, code: String)?, Never>, order: String = "") { self.continuation = continuation; self.order = order }
    }

    init() {
        let pins = PinStore(prefs)
        let trust = TrustDelegate(pins: pins)
        let session = ArmorApiClient.makeSession(delegate: trust)
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
        let schemes = SchemeMemory(prefs)
        let api = ArmorApiClient(session: session, clientTag: version, schemes: schemes)
        let saved = prefs.get("language")
        let code = Translator.pick(saved: saved, phone: Locale.current.language.languageCode?.identifier ?? "en")
        let translator = Translator(language: code)
        let settings = LockSettings(prefs)
        let auth = PhoneAuth()
        let policy = LockPolicy(settings: settings, availability: { auth.availability() })
        let gate = LockGate(policy: policy, auth: auth, translator: translator)
        let vault = SessionVault(secrets: KeychainSecrets(), prefs: prefs)
        let earlier = SavedInstallation.load(from: prefs)
        vault.forgetIfReinstalled(hasOtherSettings: earlier.endpoints.home != nil || earlier.endpoints.away != nil)   // a reinstalled app does not inherit what the Keychain kept
        self.spokenTurn = SpokenTurnModel(prefs: prefs)
        self.enrolmentReader = EnrolmentReader(session: session)
        self.schemes = schemes
        self.pins = pins; self.trust = trust; self.translator = translator; self.lockSettings = settings; self.policy = policy; self.gate = gate; self.vault = vault
        let trustedSettings = TrustedPhoneSettings(prefs)
        let phoneName = UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone"
        let made = ArmorController(api: api, vault: vault, gate: gate, lockSettings: settings, translator: translator)
        made.trusted = TrustedPhone(api: api, signer: SecureEnclaveSigner(), settings: trustedSettings, phoneName: { phoneName })
        self.controller = made
        self.trustedSettings = trustedSettings
        self.trustedOn = trustedSettings.enabled
        self.language = code
        self.installation = SavedInstallation.load(from: prefs)
        self.lockStatus = policy.status()
        self.notices = NoticePreferences.load(prefs)
        self.sounds = SoundPreferences.load(prefs)
        self.voice = VoicePreferences.load(prefs)
        self.speaksAlarms = VoicePreferences.speaks(prefs)
        self.watchRelayOn = WatchRelay.enabled(prefs)
        self.tiedToUnlock = vault.tiedToUnlock
        monitor.pathUpdateHandler = { [weak self] path in
            let place: NetworkPlace = path.usesInterfaceType(.wifi) || path.usesInterfaceType(.wiredEthernet) ? .home : (path.usesInterfaceType(.cellular) ? .away : .unknown)
            Task { @MainActor in
                guard let self else { return }
                let changed = self.place != place || self.networkAvailable != (path.status == .satisfied)
                self.place = place; self.networkAvailable = path.status == .satisfied
                if changed && path.status == .satisfied { await self.relocate() }
            }
        }
        monitor.start(queue: DispatchQueue(label: "armor.network"))
        PresenceMonitor.shared.onLeft = { [weak self] in await self?.remindOnLeaving() }
        PresenceMonitor.shared.onWord = { [weak self] word in await self?.tellPresence(word) }
        PresenceMonitor.shared.onAuthorization = { [weak self] in Task { @MainActor in self?.objectWillChange.send() } }
        PresenceMonitor.shared.apply()
        shareNoticeSettings()
        installNoticeHooks()
        installPushHooks()
    }

    /// Who answers the buttons of the notices and the watch: set at the launch, not after signing in.
    private func installNoticeHooks() {
        registerNoticeCategories()
        NotificationPresenter.shared.onAcknowledge = { [weak self] id in await self?.acknowledgeFromNotice(id) }
        NotificationPresenter.shared.onOpenCamera = { [weak self] id in await self?.openCameraFromNotice(id) }
        WatchConnectivityRelay.shared.isEnabled = watchRelayOn
        WatchConnectivityRelay.shared.acknowledge = { [weak self] alarm in await self?.acknowledgeForWatch(alarm) ?? false }
        WatchConnectivityRelay.shared.onReachable = { [weak self] in await self?.refreshSolarForWatch(force: true) }
        WatchConnectivityRelay.shared.start()
    }

    // MARK: reminder on leaving home

    private var presenceStore: PresenceStore { PresenceStore(prefs) }
    var presenceEnabled: Bool { presenceStore.enabled }
    var presenceShare: Bool { presenceStore.share }
    // MARK: picture in the notice of a camera

    private var noticePhotoStore: NoticePhotoStore { NoticePhotoStore(prefs) }
    var noticePhotoEnabled: Bool { noticePhotoStore.enabled }
    func setNoticePhotoEnabled(_ on: Bool) { noticePhotoStore.enabled = on; objectWillChange.send() }

    /// The picture of a camera as a file the notice can attach, asked of the own server with the session the phone keeps; nil without a session, an answer or a picture.
    private func noticePhotoAttachment(_ camera: String) async -> UNNotificationAttachment? {
        guard NoticePhoto.validCameraId(camera) else { return nil }
        guard await openForBackground() else { return nil }
        guard let origin = activeOrigin, let data = try? await controller.api.cameraStill(origin, cameraId: camera, limit: NoticePhoto.maxBytes), let ext = NoticePhoto.fileExtension(of: data) else { return nil }
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("armor-notice-\(UUID().uuidString).\(ext)")
        do { try data.write(to: file, options: .atomic) } catch { return nil }
        return try? UNNotificationAttachment(identifier: "armor-camera", url: file, options: nil)
    }

    var presenceHasHome: Bool { presenceStore.home != nil }
    var presenceAuthorized: Bool { PresenceMonitor.shared.authorized }

    func setPresenceEnabled(_ on: Bool) { presenceStore.enabled = on; PresenceMonitor.shared.apply() }
    func setPresenceShare(_ on: Bool) { presenceStore.share = on; PresenceMonitor.shared.apply() }
    func askPresencePermission() { PresenceMonitor.shared.askPermission() }

    /// Saves the place the phone is in as home and starts watching the circle around it.
    func saveHomeHere(_ done: @escaping (Bool) -> Void) {
        PresenceMonitor.shared.readPlace { [weak self] place in
            Task { @MainActor in
                guard let self, let place, place.valid else { done(false); return }
                self.presenceStore.home = place
                PresenceMonitor.shared.apply()
                done(true)
            }
        }
    }

    /// The phone crossed the circle: tells the server only the word, with the session the phone keeps; nothing when there is no usable session or the person turned it off.
    func tellPresence(_ word: String) async {
        guard presenceStore.share, PresenceShare.valid(word) else { return }
        guard await openForBackground(), let origin = activeOrigin else { return }
        try? await controller.api.setPresence(origin, state: word)   // tried again at the next change of side
    }

    /// The phone left home: reads whether the system is armed (nothing else is asked of the server) and says so.
    func remindOnLeaving() async {
        let store = presenceStore
        guard store.enabled else { return }
        var mode: String?
        if await openForBackground(), let origin = activeOrigin, let read = try? await controller.api.status(origin), read.hasMode { mode = read.mode }
        let now = Int64(Date().timeIntervalSince1970 * 1000)
        guard let kind = PresenceDecision.onLeft(mode: mode, lastReminderMs: store.lastReminderMs, nowMs: now) else { return }
        store.lastReminderMs = now
        switch kind {
        case .armNow: post(AlarmNotice(id: PresenceConfig.noticeId, title: tr("¿Armas la alarma?"), text: tr("Has salido de casa y el sistema está desarmado."), severity: "warning"))
        case .check: post(AlarmNotice(id: PresenceConfig.noticeId, title: tr("Comprueba la alarma"), text: tr("Has salido de casa y no he podido comprobar si la alarma está armada."), severity: "warning"))
        }
    }

    func tr(_ es: String) -> String { _ = language; return translator.tr(es) }
    func trf(_ es: String, _ args: Any...) -> String { _ = language; return Translator.fill(translator.tr(es), args) }

    // MARK: start and lock

    func start() async {
        installPushHooks()
        refreshLock()
        if installation.endpoints.home == nil && installation.endpoints.away == nil { screen = .login; return }
        if policy.openRequired() { screen = .locked; return }
        await openKept()
    }

    /// Opens with the kept session when the server still honours it.
    func openKept() async {
        guard await connect() else { screen = .login; return }
        if let origin = activeOrigin, await controller.restore(origin: origin) { enterMain() }
        else { rememberedUser = activeOrigin.flatMap { vault.rememberedLogin(origin: $0)?.username } ?? ""; screen = .login }
    }

    /// Face ID / Touch ID / passcode to get in; the way out is `forgetAndSignInAgain`.
    func unlockToOpen() async {
        switch await gate.unlockToOpen() {
        case .success, .unavailable: await openKept()
        default: break
        }
    }

    /// "I cannot": closes the kept sessions at their servers when it can, ends the trusted phone and forgets the session and the remembered login; the alarms are not touched.
    func forgetAndSignInAgain() {
        stopPolling()
        trustedOn = false
        screen = .login
        Task { await controller.abandonAll(); state = controller.state; refreshLock() }
    }

    func refreshLock() { lockStatus = policy.status() }

    func scenePhaseChanged(_ phase: ScenePhase) {
        PrivacyCover.set(phase != .active && (policy.openRequired() || secretsOnScreen))
        switch phase {
        case .background, .inactive: policy.left()
        case .active:
            if screen == .main, policy.returned() { stopPolling(); screen = .locked }
            else if screen == .main { startPolling() }
        @unknown default: break
        }
        if phase == .background { stopPolling() }
    }

    // MARK: connection

    /// Chooses the address (private at home, the other away, the other one if the chosen does not answer).
    @discardableResult
    func connect() async -> Bool {
        let selection = await Connector.select(api: controller.api, installation: installation, place: place, networkAvailable: networkAvailable, pinMismatch: { [trust] in trust.takeMismatch() }, unpaired: { [trust] in trust.takeUnpaired() }, schemes: schemes)
        switch selection {
        case .reached(let endpoint): activeOrigin = endpoint.origin; problem = nil; return true
        case .failed(let reason): activeOrigin = nil; problem = reason; return false
        }
    }

    private func addresses(of installation: SavedInstallation) -> [String] { [installation.endpoints.home?.origin, installation.endpoints.away?.origin].compactMap { $0 } }

    /// The network changed, or the server stopped answering: the address is chosen again and the session goes with it between the two of the installation.
    func relocate() async {
        guard screen == .main, !relocating else { return }
        relocating = true; defer { relocating = false }
        let before = activeOrigin
        guard await connect(), let origin = activeOrigin else { activeOrigin = before; return }
        guard origin != controller.state.origin else { return }
        if await controller.move(to: origin, sameServer: addresses(of: installation).contains(controller.state.origin ?? "")) {
            state = controller.state
            startPolling()
        } else { activeOrigin = before }
    }

    /// "Save and connect again": the address typed is the one used from now on, also by the orders. A server without a kept session asks to sign in; nothing of the other one stays.
    func saveAndReconnect(_ draft: SavedInstallation) async {
        saveInstallation(draft)
        guard await connect(), let origin = activeOrigin else { return }
        if controller.state.signedIn, origin != controller.state.origin {
            if !(await controller.move(to: origin, sameServer: false)) {
                stopPolling(); controller.leave(); state = controller.state; screen = .login
                return
            }
            state = controller.state
            startPolling()
        }
        await refresh()
    }

    /// Opens a session for something done with the app closed: the kept one of the address that answers, or the one of the other address of the installation over https.
    private func openForBackground() async -> Bool {
        let signedIn = controller.state.signedIn
        if signedIn, let active = activeOrigin, active == controller.state.origin { return true }
        guard await connect(), let origin = activeOrigin else { return false }
        if signedIn && origin == controller.state.origin { return true }
        let other = addresses(of: installation).first { $0 != origin && vault.loadSession(origin: $0) != nil }
        return await controller.move(to: origin, sameServer: true, from: signedIn ? nil : other)
    }

    func saveInstallation(_ new: SavedInstallation) {
        schemes.forgetChanged(from: installation, to: new)
        installation = new
        new.save(to: prefs)
    }

    /// A set-up QR code was scanned: the address and the authority it names are checked with the server (the code works once) and, only when both agree, the address is set and the person types
    /// their user and password. Returns what to tell the person.
    func enrol(scanned text: String) async -> String {
        guard let read = EnrolmentCode.parse(text), let picked = ServerChoice.installation(for: read.origin), let host = URL(string: read.origin)?.host else {
            return tr("Ese código no es un código de alta de A.R.M.O.R.")
        }
        // the authority the code names is waited for by the connection that asks the server for its facts, so a private authority can be paired without installing it
        if !read.caFingerprint.isEmpty { pins.expectAuthority(read.caFingerprint, for: host) }
        let facts = try? await enrolmentReader.read(read)
        pins.clearExpected(for: host)
        guard let facts, EnrolmentCode.agrees(read, facts) else { return tr("No se pudo comprobar el código de alta: ha caducado, ya se usó o el servidor no responde.") }
        saveInstallation(picked)
        return trf("Servidor añadido: %s. Escribe tu usuario y tu contraseña.", ServerChoice.label(read.origin))
    }

    /// The servers whose session is kept on this phone, the one in use first (empty while the phone is locked and the list cannot be read).
    var keptServers: [String] { ServerChoice.offered(vault.origins(), inUse: activeOrigin ?? "") }

    /// Goes back to a server the person signed in to before: its address is set (the away address of the previous one is dropped) and its kept session is tried, so the password is not asked again.
    func pickServer(_ origin: String) async {
        guard let picked = ServerChoice.installation(for: origin, current: installation) else { return }
        schemes.forgetChanged(from: installation, to: picked)
        installation = picked
        picked.save(to: prefs)
        await openKept()
    }

    var isAway: Bool {
        guard let origin = activeOrigin, let endpoint = ServerEndpoint.parse(origin) else { return false }
        return Reach.isAway(endpoint, installation: installation)
    }

    // MARK: sign in

    func signIn(username: String, password: String, remember: Bool) async {
        guard !username.isEmpty, !password.isEmpty else { show(tr("Escribe el usuario y la contraseña."), error: true); return }
        busy = true; defer { busy = false }
        guard await connect(), let origin = activeOrigin else { show(problem?.message(translator) ?? tr("La dirección del servidor no es válida."), error: true); return }
        do {
            let outcome = try await controller.signIn(origin: origin, username: username, password: password, remember: remember)
            switch outcome {
            case .done: enterMain()
            case .needsCode(let challenge): needsCode = (challenge, username, remember ? password : nil)
            }
        } catch let error as ArmorApiError { show(describe(error), error: true) }
        catch { show(tr("Algo ha fallado. Vuelve a intentarlo."), error: true) }
    }

    func submitCode(_ code: String) async {
        guard let pending = needsCode, let origin = activeOrigin else { return }
        busy = true; defer { busy = false }
        do {
            try await controller.completeSignIn(origin: origin, challenge: pending.challenge, code: code.trimmingCharacters(in: .whitespaces), username: pending.username, password: pending.password)
            needsCode = nil
            enterMain()
        } catch let error as ArmorApiError {
            show(error.status == 401 || error.status == 400 || error.status == 403 ? tr("Ese código no es correcto.") : describe(error), error: true)
        } catch { show(tr("Algo ha fallado. Vuelve a intentarlo."), error: true) }
    }

    func signOut() async {
        stopPolling()
        if let origin = activeOrigin, let token = prefs.get("push_token") { try? await controller.api.unregisterPush(origin, token: token) }
        await controller.signOut()
        state = controller.state
        screen = .login
    }

    /// The hidden panic gesture was made on the shield of the status card (see PanicGesture.swift). Silent: no message, no sound.
    func panicGesture() {
        Task { await controller.panicGesture(); state = controller.state }
    }

    private func enterMain() {
        failedReads = 0
        state = controller.state
        screen = .main
        Task { await refresh() }
        Task { voiceAvailable = ((try? await controller.api.voiceAvailable(activeOrigin ?? "")) ?? false) }
        startPolling()
        requestNotificationPermission()
        Task { await registerPush() }
        if trustedOn, state.facts.trustedDevices { Task { await controller.trustThisPhone() } }   // quietly: a server that wants a proof first is left for the switch to ask
    }

    // MARK: push

    /// The app that the Firebase file of the installation lets receive pushes: the delegate calls these.
    func installPushHooks() {
        AppDelegate.onPush = { [weak self] in await self?.refresh(); await self?.refreshSolarForWatch(); await self?.refreshServiceForWatch() }
        AppDelegate.onToken = { [weak self] token in Task { @MainActor in self?.prefs.put("push_token", token); await self?.registerPush() } }
    }

    /// Tells the server the token of this phone (a server with push off answers 409, which is not a failure).
    func registerPush() async {
        guard screen == .main, let origin = activeOrigin, let token = prefs.get("push_token") else { return }
        try? await controller.api.registerPush(origin, token: token, language: language)
    }

    // MARK: polling and notices

    func startPolling() {
        pollTask?.cancel()
        startLiveChannel()
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refresh()
                await self?.refreshSolarForWatch()
                await self?.refreshServiceForWatch()
                let base: Double = (self?.isAway ?? false) ? 10 : 5
                let seconds = LiveNotices.pollDelay(base: base, lastNotice: self?.lastNoticeAt, now: Date())
                try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            }
        }
    }

    func stopPolling() { pollTask?.cancel(); pollTask = nil; liveChannel?.stop(); liveChannel = nil }

    /// The small notices of the server (an alarm, a device, a solar device, a network node or a design changed): the app reads again at once, a burst being one read.
    private func startLiveChannel() {
        liveChannel?.stop(); liveChannel = nil
        guard let origin = activeOrigin else { return }
        let api = controller.api
        let channel = LiveChannel(origin: origin, trust: trust, cookie: { api.sessionCookie(origin) }, onNotice: { [weak self] notice in
            Task { @MainActor in self?.liveNotice(notice) }
        })
        liveChannel = channel
        channel.start()
    }

    private func liveNotice(_ notice: LiveNotice) {
        lastNoticeAt = Date()
        guard notice.type != "design", !noticeRead else { return }
        noticeRead = true
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 300_000_000)
            self?.noticeRead = false
            await self?.refresh()
        }
    }

    func loadNoticeLevels() async {
        guard let origin = activeOrigin else { return }
        noticeLevels = try? await controller.api.noticeLevels(origin)
        if let noticeLevels { controller.keepNoticeLevel(origin, noticeLevels.effective) }
    }

    /// Chooses the minimum of this person's phones (nil: the one of the server).
    func setNoticeLevel(_ level: Int?) {
        guard let origin = activeOrigin else { return }
        Task {
            do {
                let next = try await controller.api.setNoticeLevel(origin, level: level)
                controller.keepNoticeLevel(origin, next.effective)
                noticeLevels = next
            } catch { show(tr("No se pudo guardar el nivel de aviso."), error: true) }
        }
    }

    func refresh() async {
        let notices = await controller.refresh()
        state = controller.state
        if state.lastRefreshFailed && state.signedIn {
            failedReads += 1
            if failedReads >= 2 { failedReads = 0; Task { await relocate() } }
        } else { failedReads = 0 }
        if watchRelayOn && state.alarmsKnown { for message in WatchRelay.followed(active: state.active, recent: state.recent) { WatchConnectivityRelay.shared.send(path: WatchRelay.pathToWatch, payload: message) } }
        if !state.signedIn, screen == .main { stopPolling(); screen = .login; show(tr("La sesión ha caducado: inicia sesión de nuevo"), error: true) }
        for notice in notices { post(notice) }
    }

    private func registerNoticeCategories() {
        // a notice that knows its alarm carries the action "Confirm": it acknowledges the alarm with the session the phone keeps, without opening the app
        let confirm = UNNotificationAction(identifier: NoticeActions.acknowledgeActionId, title: tr("Confirmar"), options: confirmNeedsUnlock ? [.authenticationRequired] : [])
        // a notice about a camera offers to open it: the app comes to the front on the Cameras place with that camera in full screen
        let open = UNNotificationAction(identifier: NoticeActions.openCameraActionId, title: tr("Abrir cámara"), options: [.foreground])
        // when the settings of the phone hide the previews, the notice says this instead of nothing
        let placeholder = tr("Hay un aviso nuevo")
        UNUserNotificationCenter.current().setNotificationCategories([
            UNNotificationCategory(identifier: NoticeActions.categoryId, actions: [confirm], intentIdentifiers: [], hiddenPreviewsBodyPlaceholder: placeholder, options: []),
            UNNotificationCategory(identifier: NoticeActions.openCameraCategoryId, actions: [open], intentIdentifiers: [], hiddenPreviewsBodyPlaceholder: placeholder, options: []),
            UNNotificationCategory(identifier: NoticeActions.ackAndOpenCategoryId, actions: [confirm, open], intentIdentifiers: [], hiddenPreviewsBodyPlaceholder: placeholder, options: []),
        ])
    }

    var confirmNeedsUnlock: Bool { AlarmConfirmLock.required(prefs) }

    var noticeTextHidden: Bool { NoticePrivacy.hidden(prefs) }

    func setNoticeTextHidden(_ on: Bool) {
        NoticePrivacy.setHidden(prefs, on)
        shareNoticeSettings()
        objectWillChange.send()
    }

    /// False when the signature of this installation lacks the app group: the extension then cannot read the switch, and a push that arrives with the app closed keeps its text.
    var noticeGroupAvailable: Bool { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: NoticePrivacy.appGroup) != nil }

    /// Copies what the notification service extension needs to the app group.
    private func shareNoticeSettings() {
        guard let defaults = UserDefaults(suiteName: NoticePrivacy.appGroup) else { return }
        let shared = PreferencesStore(defaults)
        NoticePrivacy.setHidden(shared, noticeTextHidden)
        shared.put("language", language)
        NoticePreferences.save(shared, notices)
    }

    func setConfirmNeedsUnlock(_ on: Bool) {
        AlarmConfirmLock.setRequired(prefs, on)
        registerNoticeCategories()
        objectWillChange.send()
    }

    private func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    private func post(_ notice: AlarmNotice) {
        // What the person chose comes first: some notices are not wanted at all, and some are wanted without sound.
        let decision = notices.decide(notice)
        // the watch, only while the person turned it on and not for a notice they chose to hide
        for message in WatchRelay.messages(for: notice, enabled: watchRelayOn && decision != .hide) { WatchConnectivityRelay.shared.send(path: WatchRelay.pathToWatch, payload: message) }
        if decision == .hide { return }
        let content = UNMutableNotificationContent()
        let hidden = noticeTextHidden
        let words = NoticePrivacy.shown(title: notice.title, text: notice.text, hidden: hidden, generic: (title: "A.R.M.O.R.", text: tr("Hay un aviso nuevo")))
        content.title = words.title
        content.body = words.text
        content.threadIdentifier = "armor-alarms"
        if let category = NoticeActions.category(alarmId: notice.alarmId, cameraId: notice.cameraId) { content.categoryIdentifier = category; content.userInfo = NoticeActions.userInfo(alarmId: notice.alarmId, cameraId: notice.cameraId) }
        let critical = notice.severity == "critical"
        if decision == .silent {
            content.sound = nil
            content.interruptionLevel = .passive
        } else {
            content.interruptionLevel = critical ? .timeSensitive : .active
            if let file = sounds.fileFor(severity: notice.severity, kind: notice.kind), AlarmSounds.shared.exists(file) {
                let name = UNNotificationSoundName(rawValue: file)
                content.sound = UNNotificationSound(named: name)   // never a critical-alert sound: the app does not ask Apple for critical alerts
            } else {
                content.sound = .default
            }
        }
        let request = UNNotificationRequest(identifier: "armor-\(notice.id)", content: content, trigger: nil)   // the event id: a push for the same event replaces it
        UNUserNotificationCenter.current().add(request)
        // The picture of the camera, when the person asked for it: the notice is shown at once and replaced, without sound, by the same notice with the picture if the server gives it.
        if !hidden, let camera = notice.cameraId, NoticePhoto.wanted(enabled: noticePhotoEnabled, notice: notice) {
            Task { [weak self] in
                guard let self, let attachment = await self.noticePhotoAttachment(camera), let again = content.mutableCopy() as? UNMutableNotificationContent else { return }
                again.attachments = [attachment]; again.sound = nil; again.interruptionLevel = .passive
                try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: request.identifier, content: again, trigger: nil))
            }
        }
        if AlarmSpeech.shouldSpeak(decision, enabled: speaksAlarms, voice: voice, severity: notice.severity) {
            AlarmSpeaker.shared.say(NoticePrivacy.spoken(title: notice.title, text: notice.text, hidden: hidden, generic: tr("Hay un aviso nuevo")), voice: voice, language: language)
        }
    }

    /// The action "Open camera" of a notice: the request is held and the Cameras place is shown; it takes the request once the person is recognised and the camera is known.
    func openCameraFromNotice(_ camera: String) {
        guard OpenCamera.valid(camera) else { return }
        requestedCamera = camera
        selectedTab = .cameras
    }

    /// The action "Confirm" of a notice: the alarm is acknowledged with the session the phone keeps; if the app was woken just for this, the server is reached and the kept session tried first.
    /// When it fails a notice says so: the one that was answered is gone, and the person would think the alarm confirmed.
    func acknowledgeFromNotice(_ alarmId: String) async {
        guard NoticeActions.validAlarmId(alarmId) else { return }
        if await openForBackground(), let origin = activeOrigin, (try? await controller.api.acknowledgeAlarm(origin, id: alarmId)) != nil { return }
        post(AlarmNotice(id: PresenceConfig.noticeId + 1, title: tr("No se pudo confirmar"), text: tr("La alarma sigue sin confirmar: abre la app."), severity: "high", alarmId: alarmId))
    }

    /// The confirmation that came from the watch: the same as the action of a notice, but it says whether the server took it.
    func acknowledgeForWatch(_ alarmId: String) async -> Bool {
        guard NoticeActions.validAlarmId(alarmId) else { return false }
        // the person asked for the phone to be unlocked before an alarm is confirmed (on by default): a locked phone takes no confirmation from the wrist
        if AlarmConfirmLock.watchRefused(required: confirmNeedsUnlock, phoneLocked: !UIApplication.shared.isProtectedDataAvailable) { return false }
        guard await openForBackground(), let origin = activeOrigin else { return false }
        return (try? await controller.api.acknowledgeAlarm(origin, id: alarmId)) != nil
    }

    /// The very short solar view of the watch, only while the option of the watch is on.
    func sendSolarToWatch(_ overview: SolarOverview) {
        guard watchRelayOn, let message = WatchRelay.solarMessage(overview, { self.tr($0) }) else { return }
        watchSolarAt = ProcessInfo.processInfo.systemUptime
        WatchConnectivityRelay.shared.send(path: WatchRelay.pathToWatch, payload: WatchRelay.relayMessage(true))
        WatchConnectivityRelay.shared.send(path: WatchRelay.pathToWatch, payload: message)
    }

    /// The solar view for the watch away from the Solar screen: while the app polls, when a push wakes it and when the watch app comes within reach (`force`). The server is asked only while the
    /// option is on, the watch app can be reached now and, unless forced, the view is due. iOS gives a closed app no regular time, so nothing else keeps it fresh.
    func refreshSolarForWatch(force: Bool = false) async {
        guard watchRelayOn, screen == .main, controller.state.signedIn, WatchConnectivityRelay.shared.canSend, let origin = activeOrigin else { return }
        let now = ProcessInfo.processInfo.systemUptime
        guard force || WatchRelay.solarDue(last: watchSolarAt, now: now) else { return }
        watchSolarAt = now
        if let overview = try? await controller.api.solar(origin) { sendSolarToWatch(overview) }
    }

    /// The sessions of the battery service mode as they are now: every new event of the mode goes to the watch as an alert (never one that asks for a confirmation), only while the option of the watch is on.
    func onServiceBoard(_ board: ServiceBoard) {
        guard watchRelayOn else { return }
        let events = serviceTracker.update(board, translator)
        guard !events.isEmpty else { return }
        WatchConnectivityRelay.shared.send(path: WatchRelay.pathToWatch, payload: WatchRelay.relayMessage(true))
        for event in events { for message in WatchRelay.serviceMessages(event) { WatchConnectivityRelay.shared.send(path: WatchRelay.pathToWatch, payload: message) } }
    }

    /// One look at the battery service mode away from its screen, for the watch: while the app polls and when a push wakes it. A server without the mode, or an account that may not read it, is left for the next turn.
    func refreshServiceForWatch() async {
        guard watchRelayOn, screen == .main, controller.state.signedIn, WatchConnectivityRelay.shared.canSend, let origin = activeOrigin, state.facts.can(CapabilityAction.operate) else { return }
        if let board = try? await controller.api.serviceBoard(origin) { onServiceBoard(board) }
    }

    func setWatchRelay(_ on: Bool) {
        serviceTracker.reset()   // what changed while the option was off is not told when it comes back on
        watchRelayOn = on
        WatchRelay.setEnabled(prefs, on)
        WatchConnectivityRelay.shared.isEnabled = on
        WatchConnectivityRelay.shared.send(path: WatchRelay.pathToWatch, payload: WatchRelay.relayMessage(on))   // the watch forgets what it showed when the option goes off
    }

    func setNotices(_ next: NoticeSettings) { notices = next; NoticePreferences.save(prefs, next); shareNoticeSettings() }
    func setVoice(_ next: VoiceSettings) { voice = next; VoicePreferences.save(prefs, next) }
    func setSpeaksAlarms(_ on: Bool) { speaksAlarms = on; VoicePreferences.setSpeaks(prefs, on) }
    func setSounds(_ next: SoundSettings) {
        sounds = next
        SoundPreferences.save(prefs, next)
        AlarmSounds.shared.prune(keeping: next)
    }

    // MARK: orders

    /// Runs an order of the controller, with the proof of identity asked on a screen if the server wants it, and the result said in words.
    @discardableResult
    func order(_ done: String? = nil, waiting: String, _ action: @escaping (@escaping ElevationAsker) async throws -> Void) async -> Bool {
        busy = true; defer { busy = false }
        let asker: ElevationAsker = { [weak self] in
            guard let self else { return nil }
            return await withCheckedContinuation { continuation in
                Task { @MainActor in self.pendingElevation = ElevationRequest(continuation, order: waiting) }
            }
        }
        do {
            try await action(asker)
            state = controller.state
            if let done { show(done, error: false) }
            return true
        } catch let error as ControllerError {
            switch error {
            case .lockRefused: show(tr("No se ha confirmado con el bloqueo del teléfono: no se ha hecho nada."), error: true)
            case .readOnly: show(tr("Tu usuario solo puede mirar: no puede cambiar nada."), error: true)
            case .notAllowed: show(tr("Tu usuario no tiene permiso para esta acción."), error: true)
            case .notSignedIn: show(tr("Inicia sesión primero."), error: true)
            case .elevationDeclined: show(tr("No se ha hecho nada: hace falta confirmar tu identidad."), error: true)
            case .factsUnknown: show(tr("No se han podido leer tus permisos: no se ha hecho nada."), error: true)
            }
            return false
        } catch let error as ArmorApiError {
            // no answer at all: the order may have reached the server
            if error.status == nil && !error.message.contains("reached over https before") {
                show(tr("No se sabe si se ha hecho: comprueba el estado antes de repetirlo."), error: true)
                await refresh()
            } else { show(describe(error), error: true) }
            return false
        }
        catch { show(tr("Algo ha fallado. Vuelve a intentarlo."), error: true); return false }
    }

    /// Arms in a mode of the server. Returns nil when it was done, else the code of the refusal the picker answers by asking more (`no_zones_assigned`, `wrong_pin`, `pin_locked`,
    /// `pin_not_set`); any other failure is shown in words and returns "failed". The elevation and the lock of the phone work as for every order.
    func armInMode(_ mode: String, pin: String?, confirmUnassigned: Bool) async -> String? {
        final class Refusal: @unchecked Sendable { var code: String? }
        let refusal = Refusal()
        let done = await order(nil, waiting: trf("Armar en modo %s", ArmingText.name(mode, translator))) { asker in
            do { try await self.controller.armInMode(mode, pin: pin, confirmUnassigned: confirmUnassigned, asker: asker) }
            catch let error as ArmorApiError where ArmingText.isAskable(error.code) { refusal.code = error.code }
        }
        if let code = refusal.code { return code }
        guard done else { return "failed" }
        show(trf("Sistema armado: %s", ArmingText.name(mode, translator)), error: false)
        return nil
    }

    func answerElevation(_ request: ElevationRequest, password: String, code: String) {
        pendingElevation = nil
        request.continuation.resume(returning: (password, code))
    }

    func declineElevation(_ request: ElevationRequest) {
        pendingElevation = nil
        request.continuation.resume(returning: nil)
    }

    /// An error of the server in the words of the person.
    func describe(_ error: ArmorApiError) -> String {
        switch error.code {
        case "wrong_pin": return tr("El PIN no es correcto")
        case "pin_locked": return tr("Demasiados PIN erróneos: espera un poco")
        case "pin_not_set": return tr("Este usuario no tiene PIN: lo pone un administrador")
        default: break
        }
        if error.message.contains("reached over https before") { return tr("Este servidor ya se usó por https: no se usa http sin cifrar con él. Vuelve a usar https u olvida el servidor en los ajustes.") }
        if error.message.hasSuffix("answered something else") { return tr("El servidor contestó algo que la app no entiende.") }
        switch error.status {
        case nil: return problem?.message(translator) ?? tr("No se puede conectar con el servidor. Comprueba que el móvil esté en la misma wifi y que la dirección es correcta.")
        case 401: return tr("Usuario o contraseña incorrectos.")
        case 403: return tr("No tienes permiso para hacer esto.")
        case 404: return tr("El servidor no tiene lo que se pide. Puede que necesite actualizarse.")
        case 429: return tr("Demasiados intentos. Espera unos minutos y vuelve a probar.")
        case let code? where code >= 500: return tr("El servidor tiene un problema. Inténtalo de nuevo en un momento.")
        default: return trf("El servidor respondió HTTP %s", error.status ?? 0)
        }
    }

    func show(_ text: String, error: Bool) {
        let item = Toast(text: text, isError: error)
        toast = item
        UIAccessibility.post(notification: .announcement, argument: text)
        Task { try? await Task.sleep(nanoseconds: 4_000_000_000); if toast == item { toast = nil } }
    }

    // MARK: settings

    func chooseLanguage(_ code: String) {
        translator.select(code)
        language = translator.language
        prefs.put("language", language)
        shareNoticeSettings()
    }

    /// Changing the lock itself asks the lock first: turning it on proves it works on this phone, turning it off proves it is the person.
    func setSensitiveLock(_ on: Bool) async {
        switch await gate.prove() {
        case .success, .unavailable: lockSettings.setSensitive(on)
        default: show(tr("No se ha cambiado: no se pudo comprobar con el bloqueo del teléfono."), error: true)
        }
        refreshLock()
    }

    func setOpenLock(_ on: Bool) async {
        switch await gate.prove() {
        case .success, .unavailable: lockSettings.openApp = on
        default: show(tr("No se ha cambiado: no se pudo comprobar con el bloqueo del teléfono."), error: true)
        }
        refreshLock()
    }

    func setGrace(_ seconds: Int) { lockSettings.graceSeconds = seconds; refreshLock() }

    /// Whether the server lets a phone be a trusted one (the option of the administrator).
    var trustedOffered: Bool { state.facts.trustedDevices }

    /// The switch of the trusted phone: on registers this phone (asking for a new proof of identity first when the server wants one), off makes the server forget it.
    func setTrusted(_ on: Bool) async {
        let waiting = tr("Confiar en este teléfono")
        let asker: ElevationAsker = { [weak self] in
            guard let self else { return nil }
            return await withCheckedContinuation { continuation in
                Task { @MainActor in self.pendingElevation = ElevationRequest(continuation, order: waiting) }
            }
        }
        if !on {
            // off only when the server forgot the phone: otherwise it is still trusted there and the switch stays to try again
            if await controller.untrustThisPhone(asker: asker) { trustedSettings.enabled = false; trustedOn = false }
            else { show(tr("No se pudo quitar este teléfono en el servidor: sigue siendo de confianza."), error: true) }
            return
        }
        trustedSettings.enabled = true
        trustedOn = true
        switch await controller.trustThisPhone(asker: asker) {
        case .done: show(tr("Este teléfono ya es de confianza."), error: false)
        case .unavailable: show(tr("Este servidor no ofrece teléfonos de confianza."), error: true)
        case .failed, .needsProof, .off: show(tr("El servidor no ha aceptado este teléfono como de confianza."), error: true)
        }
    }

    func setTiedToUnlock(_ on: Bool) async {
        switch await gate.prove() {
        case .success, .unavailable:
            if !vault.setTiedToUnlock(on) { show(tr("No se ha cambiado: no se pudo comprobar con el bloqueo del teléfono."), error: true) }
        default: show(tr("No se ha cambiado: no se pudo comprobar con el bloqueo del teléfono."), error: true)
        }
        tiedToUnlock = vault.tiedToUnlock
    }

    /// Pairs the pin that a QR code of Studio carries.
    func pair(qr text: String) -> Bool {
        guard let parsed = PinStore.parseQr(text) else { return false }
        let hosts = [installation.endpoints.away, installation.endpoints.home].compactMap { endpoint -> String? in
            guard let endpoint, let url = URL(string: endpoint.origin) else { return nil }
            return url.host
        }
        for host in (parsed.host.map { [$0] } ?? hosts) { pins.add(parsed.pin, for: host) }
        return true
    }

    /// True when a server of this installation was paired before certificates were kept.
    var hasLegacyPin: Bool {
        [installation.endpoints.home, installation.endpoints.away].contains { endpoint in
            guard let endpoint, let host = URL(string: endpoint.origin)?.host else { return false }
            return pins.isLegacy(for: host)
        }
    }

    func forgetPins() {
        for endpoint in [installation.endpoints.home, installation.endpoints.away] {
            if let endpoint, let host = URL(string: endpoint.origin)?.host { pins.clear(for: host); schemes.forget(host: host) }
        }
    }
}
