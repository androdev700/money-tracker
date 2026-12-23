nonisolated struct WeekDay: Identifiable, Hashable, Sendable {
    let date: String
    let inMonth: Bool
    let isFuture: Bool

    var id: String { date }
    var isSelectable: Bool { inMonth && !isFuture }
    var number: Int { Int(date.suffix(2)) ?? 0 }
}

nonisolated enum Weeks {
    /// The month in runs of seven days, the last one ending today (or on the month's last day), padded before the 1st.
    static func of(_ month: String, today: String) -> [[WeekDay]] {
        let days = today.hasPrefix(month) ? Int(today.suffix(2)) ?? 0 : Months.dayCount(month)
        let weeks = (days + 6) / 7
        let lead = weeks * 7 - days
        return (0..<weeks).map { week in
            (0..<7).map { slot in
                let date = IST.shiftDay("\(month)-01", by: week * 7 + slot - lead)
                return WeekDay(date: date, inMonth: date.hasPrefix(month), isFuture: date > today)
            }
        }
    }

    /// Today in the current month; otherwise the last day with spend, or the month's last day if there was none.
    static func defaultDay(_ month: String, byDay: [Summary.DayTotal], today: String) -> String {
        if today.hasPrefix(month) { return today }
        return byDay.filter { $0.total > 0 }.map(\.day).max() ?? "\(month)-\(Months.dayCount(month))"
    }

    /// `day` if it can be selected in this month, otherwise the month's default day.
    static func resolveDay(_ month: String, day: String?, byDay: [Summary.DayTotal], today: String) -> String {
        if let day, of(month, today: today).joined().contains(where: { $0.date == day && $0.isSelectable }) { return day }
        return defaultDay(month, byDay: byDay, today: today)
    }

    /// Where paging lands: the day with activity nearest the same weekday, else the nearest selectable day. Nil if there is none.
    static func day(in week: [WeekDay], nearest slot: Int, byDay: [Summary.DayTotal]) -> String? {
        let open = week.enumerated().filter { $0.element.isSelectable }
        let active = open.filter { byDay.total(on: $0.element.date) != 0 }
        return (active.isEmpty ? open : active).min { abs($0.offset - slot) < abs($1.offset - slot) }?.element.date
    }

    /// "7 – 13 Dec", clamped to the month's own days.
    static func range(_ week: [WeekDay]) -> String {
        let days = week.filter(\.inMonth)
        guard let first = days.first, let last = days.last else { return "" }
        return first == last ? Labels.shortDay(first.date) : "\(first.number) – \(Labels.shortDay(last.date))"
    }
}

/// The week on screen in the chart, and where its arrows lead.
nonisolated struct WeekPage: Equatable, Sendable {
    let days: [WeekDay]
    /// The selected day's place in `days`.
    let slot: Int
    let previousDay: String?
    let nextDay: String?

    /// `day` must be one that `Weeks.resolveDay` returned for this month.
    init(summary: Summary, day: String, today: String) {
        let weeks = Weeks.of(summary.month, today: today)
        let index = weeks.firstIndex { $0.contains { $0.date == day } } ?? 0
        let days = weeks.indices.contains(index) ? weeks[index] : []
        let slot = days.firstIndex { $0.date == day } ?? 0
        let land = { (index: Int) in weeks.indices.contains(index) ? Weeks.day(in: weeks[index], nearest: slot, byDay: summary.byDay) : nil }
        self.days = days
        self.slot = slot
        previousDay = land(index - 1)
        nextDay = land(index + 1)
    }
}
