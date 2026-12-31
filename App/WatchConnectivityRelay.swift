// ARMOR-IOS-CONTROL - the Apple Watch: WatchConnectivity on the iPhone. It carries the messages of WatchRelay (ArmorCore) to the watch and takes back the confirmation.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>. GPL-3.0-or-later.
//
// Used only while the option of the watch is on (off by default). Messages are live ones; an alert (and its clear) that cannot be sent now waits only as long as the alert lives, so an old one never turns up later.
// The same carrier of the Wear OS side is the Data Layer; the contract and the rules are the same (ArmorCore/WatchRelay.swift). Nothing here has run with a real watch.
import ArmorCore
import Foundation
import WatchConnectivity

final class WatchConnectivityRelay: NSObject, WatchTransport, WCSessionDelegate {
    static let shared = WatchConnectivityRelay()
    private let outbox = WatchOutbox()

    /// Whether the option of the watch is on (set by the model; read when a confirmation arrives).
    var isEnabled = false
    /// Acknowledges an alarm with the session of the phone; true when the server took it.
    var acknowledge: ((String) async -> Bool)?
    /// The watch app came within reach: a chance to give it what it cannot keep (the solar view).
    var onReachable: (() async -> Void)?

    /// Whether a message sent now would reach the watch app: it has to be paired, installed and live.
    var canSend: Bool {
        guard WCSession.isSupported() else { return false }
        let session = WCSession.default
        return session.activationState == .activated && session.isPaired && session.isWatchAppInstalled && session.isReachable
    }

    func start() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func send(path: String, payload: String) {
        guard canSend else { if isEnabled && path == WatchRelay.pathToWatch { outbox.keep(payload) }; return }
        WCSession.default.sendMessage(["path": path, "text": payload], replyHandler: nil, errorHandler: nil)
    }

    /// What waited for the watch, while it is still alive.
    private func flush() {
        let waiting = outbox.drain()
        guard isEnabled, !waiting.isEmpty else { return }
        send(path: WatchRelay.pathToWatch, payload: WatchRelay.relayMessage(true))
        for payload in waiting { send(path: WatchRelay.pathToWatch, payload: payload) }
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) { if canSend { flush() } }

    func sessionReachabilityDidChange(_ session: WCSession) {
        if session.isReachable { flush(); Task { await onReachable?() } }
    }

    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) { session.activate() }

    /// The confirmation of the watch: a request, acted on only for an alert the phone sent a moment ago, once, with the session the phone keeps; then the watch is told what happened.
    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        guard isEnabled, message["path"] as? String == WatchRelay.pathToPhone, let text = message["text"] as? String, let asked = WatchRelay.parseAck(text) else { return }
        // an alert this phone did not send, one that expired or one already used is answered as not done too: the watch is waiting
        let found = WatchRelay.alarmToAcknowledge(enabled: true, text: text)
        Task {
            var done = false
            if let found {
                done = await acknowledge?(found.alarmId) == true
                if !done { WatchRelay.sent.remember(alertId: found.alertId, alarmId: found.alarmId, ttlSeconds: WatchRelay.otherTtlSeconds) }   // not taken: the watch may ask again
            }
            for answer in WatchRelay.answers(asked, done: done) { send(path: WatchRelay.pathToWatch, payload: answer) }
        }
    }
}
