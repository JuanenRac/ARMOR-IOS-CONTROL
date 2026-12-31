// ARMOR-IOS-CONTROL - the times of the server (ISO 8601, in UTC) as the person reads them: in the time zone of the phone.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>. GPL-3.0-or-later.
import Foundation

public enum TimeText {
    /// The moment a text of the server names, with or without fractions of a second; nil when it names none.
    public static func date(_ iso: String) -> Date? {
        let plain = ISO8601DateFormatter()
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let text = iso.trimmingCharacters(in: .whitespaces)
        return fractional.date(from: text) ?? plain.date(from: text)
    }

    private static func format(_ date: Date, _ pattern: String, _ timeZone: TimeZone) -> String {
        let out = DateFormatter()
        out.locale = Locale(identifier: "en_US_POSIX")
        out.timeZone = timeZone
        out.dateFormat = pattern
        return out.string(from: date)
    }

    /// "05/03/2026 10:42"; a text that is not a time is shown as it came.
    public static func full(_ iso: String, timeZone: TimeZone = .current) -> String {
        date(iso).map { format($0, "dd/MM/yyyy HH:mm", timeZone) } ?? iso
    }

    /// "10:42" today, "05/03 10:42" another day; nil for a text that is not a time.
    public static func short(_ iso: String, now: Date, timeZone: TimeZone = .current) -> String? {
        guard let then = date(iso) else { return nil }
        return short(then, now: now, timeZone: timeZone)
    }

    public static func short(_ then: Date, now: Date, timeZone: TimeZone = .current) -> String {
        format(then, format(then, "yyyyMMdd", timeZone) == format(now, "yyyyMMdd", timeZone) ? "HH:mm" : "dd/MM HH:mm", timeZone)
    }
}
