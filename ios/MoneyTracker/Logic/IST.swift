import Foundation

/// India's clock. Nothing here follows the phone's region, calendar, time zone or 12/24-hour setting.
/// Give `calendar`, `timeZone` and `locale` to a `DatePicker` through its environment.
nonisolated enum IST {
    static let timeZone = TimeZone(identifier: "Asia/Kolkata")!
    static let locale = Locale(identifier: "en_IN")
    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        calendar.locale = locale
        return calendar
    }()

    /// "2026-10-14"
    static func today(_ now: Date) -> String { String(serverDate(now).prefix(10)) }

    /// "2026-10-14T09:05", the form the server accepts for `txn_at`.
    static func serverDate(_ date: Date) -> String {
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        return String(format: "%04d-%02d-%02dT%02d:%02d", c.year!, c.month!, c.day!, c.hour!, c.minute!)
    }

    /// Reads a server date, with or without a time, as India's local time.
    static func date(_ serverDate: String) -> Date? {
        let parts = serverDate.prefix(16).split { !$0.isNumber }.compactMap { Int($0) }
        guard parts.count >= 3 else { return nil }
        let time = parts.count >= 5 ? (parts[3], parts[4]) : (0, 0)
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: time.0, minute: time.1))
    }

    static func shiftDay(_ day: String, by days: Int) -> String {
        guard let date = date(day), let shifted = calendar.date(byAdding: .day, value: days, to: date) else { return day }
        return today(shifted)
    }

    /// The same time on another day, for the editor's Today and Yesterday buttons.
    static func move(_ serverDate: String, to day: String) -> String { day + serverDate.dropFirst(10) }
}
