// swift-tools-version:5.9
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
// GPL-3.0-or-later - see LICENSE
// ARMOR-IOS-CONTROL - the rules of the iPhone app (server link, models, languages, lock policy) in a package with no UIKit or SwiftUI, so they are tested without a phone.
import PackageDescription

let package = Package(
    name: "ArmorCore",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [.library(name: "ArmorCore", targets: ["ArmorCore"])],
    targets: [
        .target(name: "ArmorCore", resources: [.copy("Resources/i18n"), .copy("Resources/alarm_codes.json"), .copy("Resources/alarm_facts.json"), .copy("Resources/polling.json"), .copy("Resources/weather.json"), .copy("Resources/security.json"), .copy("Resources/solar_view.json")]),
        .testTarget(name: "ArmorCoreTests", dependencies: ["ArmorCore"], resources: [.copy("Fixtures")]),
    ]
)
