// ARMOR-IOS-CONTROL - the cameras: a grid of live pictures (only the tiles on screen run, at most six), a full view with a pad to move the camera, and a snapshot.
// The picture comes from the server, never from the camera: the app has no camera password. The stream is asked again, waiting longer each time, if it drops.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>. GPL-3.0-or-later.
import SwiftUI
import UIKit
import ArmorCore

@MainActor
final class CameraList: ObservableObject {
    @Published var cameras: [CameraView] = []
    @Published var health: [String: String] = [:]
    @Published var recording: Set<String> = []
    @Published var loaded = false

    func load(model: AppModel) async {
        guard let origin = model.activeOrigin else { return }
        let api = model.controller.api
        cameras = (try? await api.cameraViews(origin)) ?? cameras
        let list = (try? await api.cameraStatus(origin)) ?? []
        health = Dictionary(list.map { ($0.id, $0.status) }, uniquingKeysWith: { _, last in last })
        if let catalogue = try? await api.media(origin) { recording = catalogue.activeCameraIds }
        loaded = true
    }
}

struct CamerasView: View {
    @EnvironmentObject var model: AppModel
    @StateObject private var list = CameraList()
    @State private var visible: [String] = []
    /// The camera a notice asked to open: shown in full screen on top of the grid.
    @State private var opened: CameraView?
    @State private var showOpened = false

    var body: some View {
        NavigationStack {
            ScrollView {
                if list.cameras.isEmpty && list.loaded {
                    Text(model.tr("Sin cámaras")).foregroundColor(Theme.muted).padding()
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), spacing: 10)], spacing: 10) {
                    // a camera with two lenses in one picture is two windows, each with its half
                    ForEach(withLensWindows(list.cameras, model.translator)) { camera in
                        NavigationLink {
                            CameraDetail(camera: camera)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                CameraTile(camera: camera, live: CameraGrid.live(visible: visible).contains(camera.id))
                                    .onAppear { if !visible.contains(camera.id) { visible.append(camera.id) } }
                                    .onDisappear { visible.removeAll { $0 == camera.id } }
                                HStack {
                                    Text(camera.name).font(.caption.weight(.semibold)).foregroundColor(.white)
                                    Spacer()
                                    if list.recording.contains(camera.serverId) { Image(systemName: "record.circle.fill").foregroundColor(Theme.danger).accessibilityLabel(model.tr("Grabando")) }
                                    Circle().fill(list.health[camera.serverId] == "online" ? Theme.ok : Theme.amber).frame(width: 8, height: 8)
                                        .accessibilityLabel(list.health[camera.serverId] == "online" ? model.tr("en línea") : model.tr("sin señal"))
                                }
                            }
                        }
                    }
                }.padding()
            }
            .background(Theme.background)
            .navigationTitle(model.tr("Cámaras"))
            .task { await list.load(model: model); takeRequest() }
            .refreshable { await list.load(model: model) }
            .onChange(of: model.requestedCamera) { _ in takeRequest() }
            .onChange(of: list.loaded) { _ in takeRequest() }
            .navigationDestination(isPresented: $showOpened) { if let camera = opened { CameraDetail(camera: camera) } }
        }
    }

    /// A notice asked to open a camera: once the list is here, it is shown in full screen; a camera the server does not have is forgotten.
    private func takeRequest() {
        guard let id = model.requestedCamera else { return }
        switch OpenCamera.resolve(requested: id, cameras: withLensWindows(list.cameras, model.translator), loaded: list.loaded) {
        case .wait: return
        case .open(let camera): opened = camera; showOpened = true; model.requestedCamera = nil
        case .drop: model.requestedCamera = nil
        }
    }
}

struct CameraTile: View {
    @EnvironmentObject var model: AppModel
    let camera: CameraView
    let live: Bool
    @StateObject private var stream = MjpegStream()

    var body: some View {
        ZStack {
            Rectangle().fill(Theme.surface)
            if let image = stream.image {
                Image(uiImage: image).resizable().scaledToFit()
            } else {
                Image(systemName: camera.liveVideoAvailable ? "video" : "video.slash").foregroundColor(Theme.muted)
            }
            SignalNotice(stream: stream)
        }
        .aspectRatio(16.0 / 9.0, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .onChange(of: live) { _ in update() }
        .onAppear { update() }
        .onDisappear { stream.stop() }
    }

    private func update() {
        if live && camera.liveVideoAvailable, let origin = model.activeOrigin {
            stream.half = camera.lens
            stream.start(api: model.controller.api, trust: model.trust, origin: origin, cameraId: camera.serverId, quality: CameraQuality.requested(away: model.place == .away, tile: true))
        } else { stream.stop() }
    }
}

struct CameraDetail: View {
    @EnvironmentObject var model: AppModel
    let camera: CameraView
    @StateObject private var stream = MjpegStream()
    @State private var pad = false
    @State private var recording = false

    var body: some View {
        VStack(spacing: 12) {
            ZStack {
                Rectangle().fill(Theme.surface)
                if let image = stream.image { Image(uiImage: image).resizable().scaledToFit() }
                else { ProgressView().tint(Theme.accent) }
                SignalNotice(stream: stream)
            }
            .aspectRatio(16.0 / 9.0, contentMode: .fit)
            HStack {
                Button { Task { await snapshot() } } label: { Label(model.tr("Foto"), systemImage: "camera") }
                Button { Task { await record() } } label: { Label(recording ? model.tr("Parar grabación") : model.tr("Grabar"), systemImage: recording ? "stop.circle.fill" : "record.circle") }
                if camera.hasMovement { Button { pad.toggle() } label: { Label(model.tr("Mover la cámara"), systemImage: "dpad") } }
            }.buttonStyle(.bordered).tint(Theme.accent).disabled(!model.state.facts.can(CapabilityAction.cameraControl))
            if pad { PtzPad(pan: camera.canPanTilt, zoom: camera.canZoom) { command in Task { await ptz(command) } } }
            Spacer()
        }
        .padding()
        .background(Theme.background)
        .navigationTitle(camera.name)
        .onAppear { if let origin = model.activeOrigin { stream.half = camera.lens; stream.start(api: model.controller.api, trust: model.trust, origin: origin, cameraId: camera.serverId) } }
        .onDisappear { stream.stop() }
        .task { await readRecording() }
    }

    private func readRecording() async {
        guard let origin = model.activeOrigin, let catalogue = try? await model.controller.api.media(origin) else { return }
        recording = catalogue.activeCameraIds.contains(camera.serverId)
    }

    private func record() async {
        guard let origin = model.activeOrigin else { return }
        let start = !recording
        if await model.order(start ? model.tr("Grabando") : model.tr("Grabación guardada."), waiting: model.trf("Cambiar la grabación de %s", camera.name), { _ in try await model.controller.api.recording(origin, cameraId: camera.serverId, start: start) }) {
            recording = start
        }
    }

    private func snapshot() async {
        guard let origin = model.activeOrigin else { return }
        await model.order(model.tr("Foto guardada."), waiting: model.trf("Tomar una foto con %s", camera.name)) { _ in try await model.controller.api.snapshot(origin, cameraId: camera.serverId) }
    }

    private func ptz(_ command: String) async {
        guard let origin = model.activeOrigin else { return }
        do { try await model.controller.api.ptz(origin, cameraId: camera.serverId, command: command) }
        catch { model.show(model.tr("La cámara no ha podido moverse."), error: true) }
    }
}

struct PtzPad: View {
    @EnvironmentObject var model: AppModel
    let pan: Bool
    let zoom: Bool
    let action: (String) -> Void
    var body: some View {
        VStack(spacing: 6) {
            if pan {
                key("chevron.up", "up", model.tr("Arriba"))
                HStack(spacing: 6) { key("chevron.left", "left", model.tr("Izquierda")); key("stop.fill", "stop", model.tr("Parar")); key("chevron.right", "right", model.tr("Derecha")) }
                key("chevron.down", "down", model.tr("Abajo"))
            }
            if zoom { HStack(spacing: 6) { key("minus.magnifyingglass", "zoomOut", model.tr("Alejar")); key("stop.fill", "stop", model.tr("Parar")); key("plus.magnifyingglass", "zoomIn", model.tr("Acercar")) } }
        }
    }
    private func key(_ symbol: String, _ command: String, _ label: String) -> some View {
        Button { action(command) } label: { Image(systemName: symbol).frame(width: 52, height: 44).background(Theme.surface, in: RoundedRectangle(cornerRadius: 10)) }
            .accessibilityLabel(label).tint(Theme.accent)
    }
}

/// Reads a stream with a delegate (the pieces arrive as the camera sends them) and applies the same certificate rules as the rest of the app.
final class MjpegLoader: NSObject, URLSessionDataDelegate {
    private var parser = MjpegFrameParser()
    private let trust: TrustDelegate
    private let onFrame: (Data) -> Void
    private let onEnd: () -> Void
    private var session: URLSession?

    init(trust: TrustDelegate, onFrame: @escaping (Data) -> Void, onEnd: @escaping () -> Void) {
        self.trust = trust; self.onFrame = onFrame; self.onEnd = onEnd
    }

    func open(_ url: URL) {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 3600
        let made = URLSession(configuration: configuration, delegate: self, delegateQueue: nil)
        session = made
        made.dataTask(with: url).resume()
    }

    func close() { session?.invalidateAndCancel(); session = nil }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) { for frame in parser.feed(data) { onFrame(frame) } }
    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) { onEnd() }
    func urlSession(_ session: URLSession, didReceive challenge: URLAuthenticationChallenge, completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        trust.urlSession(session, didReceive: challenge, completionHandler: completionHandler)
    }
}

/// One live picture: opens the stream the server relays, cuts it into JPEGs and shows the newest. A dropped stream is asked for again after 1, 2, 4... seconds (30 at most).
@MainActor
final class MjpegStream: ObservableObject {
    @Published var image: UIImage?
    /// When the last picture came, and since when one is being waited for; both nil while the stream is off.
    @Published private(set) var lastFrameAt: Date?
    @Published private(set) var startedAt: Date?
    /// The part of the picture this window shows: a camera with two lenses in one stream has a window for each half.
    var half: LensHalf = .whole
    private var task: Task<Void, Never>?
    private var loader: MjpegLoader?
    private var runningFor: String?

    func start(api: ArmorApi, trust: TrustDelegate, origin: String, cameraId: String, quality: String = "auto") {
        if runningFor == cameraId, task != nil { return }
        stop()
        runningFor = cameraId
        startedAt = Date()
        task = Task { [weak self] in
            var backoff = Backoff()
            while !Task.isCancelled {
                if let address = try? await api.streamTicket(origin, cameraId: cameraId, quality: quality), let url = URL(string: address) {
                    await self?.run(url: url, trust: trust, backoff: &backoff)
                }
                if Task.isCancelled { break }
                backoff.failed()
                try? await Task.sleep(nanoseconds: UInt64(backoff.delaySeconds * 1_000_000_000))
            }
        }
    }

    /// Returns when the stream ends or fails.
    private func run(url: URL, trust: TrustDelegate, backoff: inout Backoff) async {
        var gotPicture = false
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
            let once = Once(done)
            let made = MjpegLoader(trust: trust, onFrame: { [weak self] data in
                // one picture decoded at a time, the newest wins: a slow phone drops pictures instead of piling them up
                if let picture = UIImage(data: data) { Task { @MainActor in if let stream = self { stream.image = picture.showing(stream.half); stream.lastFrameAt = Date() } } }
                gotPicture = true
            }, onEnd: { once.finish() })
            loader = made
            made.open(url)
        }
        loader?.close(); loader = nil
        if gotPicture { backoff.succeeded() }
    }

    func stop() { task?.cancel(); task = nil; loader?.close(); loader = nil; runningFor = nil; startedAt = nil; lastFrameAt = nil }
}

/// Over a picture that stopped coming: the last one would otherwise look live.
struct SignalNotice: View {
    @EnvironmentObject var model: AppModel
    @ObservedObject var stream: MjpegStream

    var body: some View {
        TimelineView(.periodic(from: Date(), by: 1)) { context in
            if let since = stream.lastFrameAt ?? stream.startedAt, context.date.timeIntervalSince(since) > 8 {
                Text(stream.lastFrameAt.map { model.trf("Sin señal desde %s", TimeText.short($0, now: context.date)) } ?? model.tr("Sin señal de la cámara"))
                    .font(.caption.weight(.semibold)).padding(6).foregroundColor(.white).background(Color.black.opacity(0.7), in: RoundedRectangle(cornerRadius: 6))
            }
        }
    }
}

/// Resumes a continuation once, whatever the number of times the stream says it ended.
final class Once: @unchecked Sendable {
    private var continuation: CheckedContinuation<Void, Never>?
    private let lock = NSLock()
    init(_ continuation: CheckedContinuation<Void, Never>) { self.continuation = continuation }
    func finish() { lock.lock(); let c = continuation; continuation = nil; lock.unlock(); c?.resume() }
}

extension UIImage {
    /// The part of the picture a window of a camera with two lenses shows (the whole of it for an ordinary camera).
    func showing(_ half: LensHalf) -> UIImage {
        guard half != .whole, let source = cgImage else { return self }
        let crop = LensCrop.of(half)
        let height = CGFloat(source.height)
        let rectangle = CGRect(x: 0, y: (CGFloat(crop.y) * height).rounded(), width: CGFloat(source.width), height: (CGFloat(crop.height) * height).rounded())
        guard let part = source.cropping(to: rectangle) else { return self }
        return UIImage(cgImage: part, scale: scale, orientation: imageOrientation)
    }
}
