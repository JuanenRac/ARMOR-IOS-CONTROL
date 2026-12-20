// ARMOR-IOS-CONTROL - the field for a password, PIN or key: hidden at first, with an eye to show what was typed and hide it again.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>. GPL-3.0-or-later.
//
// Every field that hides what is typed goes through this one (a check in the tests fails when another one appears), so the person can always see what was typed.
import SwiftUI

struct SecretField: View {
    @EnvironmentObject var model: AppModel
    private let title: String
    private let text: Binding<String>
    private let identifier: String?
    @State private var revealed = false

    init(_ title: String, text: Binding<String>, identifier: String? = nil) {
        self.title = title
        self.text = text
        self.identifier = identifier
    }

    var body: some View {
        HStack {
            if revealed {
                TextField(title, text: text).textInputAutocapitalization(.never).autocorrectionDisabled().accessibilityIdentifier(identifier ?? "")
            } else {
                SecureField(title, text: text).accessibilityIdentifier(identifier ?? "")
            }
            Button { revealed.toggle() } label: { Image(systemName: revealed ? "eye.slash" : "eye") }
                .buttonStyle(.borderless)
                .accessibilityLabel(revealed ? model.tr("Ocultar contraseña") : model.tr("Mostrar contraseña"))
        }
    }
}
