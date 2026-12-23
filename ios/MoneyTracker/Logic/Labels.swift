import Foundation

/// Dates in words. The names are written out because the system's en_IN ones change between iOS versions.
nonisolated enum Labels {
    private static let months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    private static let shortMonths = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sept", "Oct", "Nov", "Dec"]
    private static let weekdays = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]

    /// "December 2026"
    static func month(_ month: String) -> String {
        Months.split(month).map { "\(months[$0.number - 1]) \($0.year)" } ?? month
    }

    /// "December"
    static func monthName(_ month: String) -> String {
        Months.split(month).map { months[$0.number - 1] } ?? month
    }

    /// "Dec"
    static func shortMonthName(_ month: String) -> String {
        Months.split(month).map { shortMonths[$0.number - 1] } ?? month
    }

    /// "Today", "Yesterday" or "Wed, 23 Dec"
    static func day(_ day: String, today: String) -> String { relativeDay(day, today: today) ?? weekdayAndDay(day) }

    /// "Today", "Yesterday" or "Wednesday, 23 Dec"
    static func longDay(_ day: String, today: String) -> String {
        relativeDay(day, today: today) ?? format(day) { "\($0.weekday), \($0.day) \($0.month)" }
    }

    /// "Wed, 23 Dec"
    static func weekdayAndDay(_ day: String) -> String { format(day) { "\($0.weekday.prefix(3)), \($0.day) \($0.month)" } }

    /// "23 Dec"
    static func shortDay(_ day: String) -> String { format(day) { "\($0.day) \($0.month)" } }

    /// "Wed, 23 Dec 2026"
    static func fullDate(_ day: String) -> String { format(day) { "\($0.weekday.prefix(3)), \($0.day) \($0.month) \($0.year)" } }

    /// "W"
    static func weekdayLetter(_ day: String) -> String { format(day) { "\($0.weekday.prefix(1))" } }

    /// "9:05 pm". Empty at noon, which is what the server stores when it only knows the day.
    static func time(_ serverDate: String) -> String {
        let time = serverDate.dropFirst(11).prefix(5)
        let parts = time.split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2, time != "12:00" else { return "" }
        return clock(hour: parts[0], minute: parts[1], am: "am", pm: "pm")
    }

    /// "just now", "5 min ago", "3 h ago" or "23 Dec, 9:05 PM", for a UTC timestamp such as the last sync's.
    static func ago(_ timestamp: String, now: Date) -> String {
        let withFraction = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
        guard let date = (try? withFraction.parse(timestamp)) ?? (try? Date.ISO8601FormatStyle().parse(timestamp)) else { return timestamp }
        let seconds = now.timeIntervalSince(date)
        if seconds < 60 { return "just now" }
        if seconds < 3600 { return "\(Int(seconds / 60)) min ago" }
        if seconds < 86400 { return "\(Int(seconds / 3600)) h ago" }
        let c = IST.calendar.dateComponents([.hour, .minute], from: date)
        return "\(shortDay(IST.today(date))), \(clock(hour: c.hour!, minute: c.minute!, am: "AM", pm: "PM"))"
    }

    /// "1 spend", "2 spends"
    static func plural(_ count: Int, _ word: String) -> String { "\(count) \(word)\(count == 1 ? "" : "s")" }

    private static func relativeDay(_ day: String, today: String) -> String? {
        if day == today { return "Today" }
        return day == IST.shiftDay(today, by: -1) ? "Yesterday" : nil
    }

    private static func clock(hour: Int, minute: Int, am: String, pm: String) -> String {
        String(format: "%d:%02d ", (hour + 11) % 12 + 1, minute) + (hour < 12 ? am : pm)
    }

    private static func format(_ day: String, _ text: ((weekday: String, day: Int, month: String, year: Int)) -> String) -> String {
        guard let date = IST.date(day) else { return day }
        let c = IST.calendar.dateComponents([.weekday, .day, .month, .year], from: date)
        return text((weekdays[c.weekday! - 1], c.day!, shortMonths[c.month! - 1], c.year!))
    }
}
