// ARMOR-IOS-CONTROL - the notice level (1 to 10, 10 the most serious) under which this phone is not told. The server keeps one minimum for the house and, for each person, their own;
// the app applies the same one the server applies to the push messages. A server without notice levels answers 404 and nothing is filtered.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>. GPL-3.0-or-later.
import Foundation

/// `own` is the choice of the person (nil: the one of the server), `server` the minimum of the house and `effective` the one that applies.
public struct NoticeLevels: Equatable, Sendable {
    public let own: Int?
    public let server: Int
    public let effective: Int

    public init(own: Int?, server: Int, effective: Int) { self.own = own; self.server = server; self.effective = effective }

    public static func parse(_ json: JSON) -> NoticeLevels? {
        func level(_ key: String) -> Int? {
            let value = json.int(key, 0)
            return (1...10).contains(value) ? value : nil
        }
        guard let server = level("server_min_level") else { return nil }
        return NoticeLevels(own: level("min_level"), server: server, effective: level("effective_min_level") ?? server)
    }
}
