// ARMOR-IOS-CONTROL - every field that hides what is typed has an eye to show it and hide it again.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>. GPL-3.0-or-later.
import XCTest

final class PasswordEyeTests: XCTestCase {
    private func root() -> URL {
        var folder = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { folder.deleteLastPathComponent(); if FileManager.default.fileExists(atPath: folder.appendingPathComponent("App/SecretField.swift").path) { break } }
        return folder
    }

    func testOnlyTheSharedFieldHidesWhatIsTypedAndItHasTheEyeInTheEightLanguages() throws {
        let app = root().appendingPathComponent("App")
        let files = try FileManager.default.contentsOfDirectory(atPath: app.path).filter { $0.hasSuffix(".swift") }
        XCTAssertGreaterThan(files.count, 20)
        for name in files where name != "SecretField.swift" {
            let text = try String(contentsOf: app.appendingPathComponent(name), encoding: .utf8)
            XCTAssertFalse(text.contains("SecureField("), "\(name) hides a field without an eye: use SecretField")
        }
        let field = try String(contentsOf: app.appendingPathComponent("SecretField.swift"), encoding: .utf8)
        XCTAssertTrue(field.contains("@State private var revealed = false"))
        XCTAssertTrue(field.contains("revealed.toggle()"))
        XCTAssertTrue(field.contains("Mostrar contraseña") && field.contains("Ocultar contraseña"))
        let catalogues = root().appendingPathComponent("Sources/ArmorCore/Resources/i18n")
        for language in ["en", "de", "fr", "it", "ja", "zh", "pt"] {
            let data = try Data(contentsOf: catalogues.appendingPathComponent("\(language).json"))
            let table = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: String])
            for key in ["Mostrar contraseña", "Ocultar contraseña"] {
                let value = try XCTUnwrap(table[key], "\(language) lacks \(key)")
                XCTAssertNotEqual(value, key, "\(language) leaves \(key) in Spanish")
            }
        }
    }
}
