// ARMOR-IOS-CONTROL - hides the content of the app in the app switcher while opening it asks for Face ID, Touch ID or the passcode.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>. GPL-3.0-or-later.
import UIKit

/// A window of its own above everything, so an open sheet is covered too.
@MainActor
enum PrivacyCover {
    private static var window: UIWindow?

    static func set(_ covered: Bool) {
        guard covered else { window?.isHidden = true; window = nil; return }
        guard window == nil, let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return }
        let cover = UIWindow(windowScene: scene)
        cover.windowLevel = .alert + 1
        let controller = UIViewController()
        controller.view.backgroundColor = .black
        cover.rootViewController = controller
        cover.isHidden = false
        window = cover
    }
}
