import Foundation

/// Months are "YYYY-MM" and days "YYYY-MM-DD", so they compare as text.
nonisolated enum Months {
    static func current(_ today: String) -> String { String(today.prefix(7)) }

    static func shift(_ month: String, by delta: Int) -> String {
        guard let (year, number) = split(month) else { return month }
        let months = year * 12 + number - 1 + delta
        return String(format: "%04d-%02d", months / 12, months % 12 + 1)
    }

    static func dayCount(_ month: String) -> Int {
        guard let first = IST.date("\(month)-01") else { return 0 }
        return IST.calendar.range(of: .day, in: .month, for: first)!.count
    }

    /// `month` if it is a real one that has started, otherwise the current month.
    static func valid(_ month: String?, today: String) -> String {
        guard let month, month.wholeMatch(of: /[0-9]{4}-(0[1-9]|1[0-2])/) != nil, month <= current(today) else { return current(today) }
        return month
    }

    static func split(_ month: String) -> (year: Int, number: Int)? {
        let parts = month.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 2, 1...12 ~= parts[1] else { return nil }
        return (parts[0], parts[1])
    }
}
