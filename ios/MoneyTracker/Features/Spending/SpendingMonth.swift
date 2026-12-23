/// A month's summary and spends, always of the same month, with the chart worked out once instead of on every tap.
nonisolated struct SpendingMonth: Equatable, Sendable {
    struct Bar: Identifiable, Equatable, Sendable {
        let day: WeekDay
        let total: Int
        let height: Double
        let isOffScale: Bool
        /// What VoiceOver says.
        let label: String
        var id: String { day.id }
    }

    struct Week: Identifiable, Equatable, Sendable {
        /// Counted from the end, where a month opens, so another month's bars grow out of the ones on screen.
        let id: Int
        let bars: [Bar]

        func slot(of day: String) -> Int? { bars.firstIndex { $0.id == day } }
    }

    let summary: Summary
    let txns: [Txn]
    let today: String
    let weeks: [Week]

    var month: String { summary.month }
    var isCurrent: Bool { month == Months.current(today) }

    init(summary: Summary, txns: [Txn], today: String) {
        self.summary = summary
        self.txns = txns
        self.today = today
        let top = Bars.scaleTop(summary.byDay.map(\.total))
        let days = Weeks.of(summary.month, today: today)
        weeks = days.enumerated().map { index, week in
            Week(id: days.count - 1 - index, bars: week.map { day in
                let total = summary.byDay.total(on: day.date)
                return Bar(
                    day: day, total: total, height: Bars.height(total, top: top), isOffScale: Bars.isOffScale(total, top: top),
                    label: Days.spoken(day, summary: summary, txns: txns)
                )
            })
        }
    }

    /// `day` if this month has it, otherwise the day the chart picks itself.
    func resolve(_ day: String?) -> String { Weeks.resolveDay(month, day: day, byDay: summary.byDay, today: today) }

    func weekIndex(of day: String) -> Int { weeks.firstIndex { $0.slot(of: day) != nil } ?? 0 }

    /// Where paging from `day` to another week lands. Nil when there is no such week.
    func day(inWeek index: Int, from day: String) -> String? {
        guard weeks.indices.contains(index) else { return nil }
        let slot = weeks[weekIndex(of: day)].slot(of: day) ?? 0
        return Weeks.day(in: weeks[index].bars.map(\.day), nearest: slot, byDay: summary.byDay)
    }

    func purchases(on day: String) -> [Txn] { txns.filter { $0.day == day } }

    func spends(in category: CategoryFilter) -> [Txn] { txns.filter { $0.categoryId == category.categoryId } }

    func total(of category: CategoryFilter) -> Summary.CategoryTotal? { summary.byCategory.first { $0.categoryId == category.categoryId } }
}

nonisolated extension CategoryFilter {
    var categoryId: Int? {
        if case .id(let id) = self { id } else { nil }
    }
}
