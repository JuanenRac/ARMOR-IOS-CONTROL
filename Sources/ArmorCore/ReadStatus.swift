// ARMOR-IOS-CONTROL - how old what a screen shows is: the screens ask again every few seconds, and a server that stops answering must not leave old figures looking live.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>. GPL-3.0-or-later.
import Foundation

public struct ReadStatus: Equatable, Sendable {
    /// When the last good answer came; nil while none has.
    public private(set) var lastGood: Date?
    public private(set) var failures = 0
    public init() {}

    public mutating func succeeded(at now: Date = Date()) { lastGood = now; failures = 0 }
    public mutating func failed() { failures += 1 }

    /// One lost answer says nothing; two in a row do, and so does a first one that never came.
    public var silent: Bool { failures >= 2 }

    /// The words over the figures while the server is silent; nil while it answers.
    public func notice(_ t: Translator, now: Date = Date()) -> String? {
        guard silent else { return nil }
        guard let lastGood else { return t.tr("Servidor sin respuesta") }
        return t.trf("Servidor sin respuesta: datos de las %s", TimeText.short(lastGood, now: now))
    }
}
