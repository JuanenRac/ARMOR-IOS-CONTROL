// ARMOR-IOS-CONTROL - A.R.M.O.R. on the iPhone: the operator's window on ARMOR-SERVER.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>. GPL-3.0-or-later.
import SwiftUI

@main
struct ArmorApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var model = AppModel.shared
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .environmentObject(model.spokenTurn)
                .preferredColorScheme(.dark)
                .task { await model.start() }
                .onChange(of: scenePhase) { phase in model.scenePhaseChanged(phase) }
        }
    }
}
