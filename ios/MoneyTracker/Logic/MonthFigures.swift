/// How the month compares with the one before, on Home. A month so far only compares with the same days of the last one.
nonisolated struct Comparison: Equatable, Sendable {
    enum Trend: Sendable { case up, down, level }

    let label: String
    let value: String
    let trend: Trend

    init(_ summary: Summary, today: String) {
        let previous = Months.shift(summary.month, by: -1)
        let base = summary.prevToDate ?? summary.prevTotal
        let day = min(Int(today.suffix(2)) ?? 1, Months.dayCount(previous))
        let period = summary.prevToDate == nil ? Labels.monthName(previous) : "\(day > 1 ? "1–" : "")\(day) \(Labels.shortMonthName(previous))"

        guard base > 0 else {
            self.init(label: period, value: base < 0 ? "Net refund" : "No spends", trend: .level)
            return
        }
        let ratio = Double(summary.total) / Double(base)
        let percent = Int(((ratio - 1) * 100).roundedHalfUp)
        let (value, trend): (String, Trend) = switch percent {
        case _ where summary.total < 0: ("\(Money.short(base - summary.total)) less", .down)
        case 0: ("About equal", .level)
        case 900...: ("\(Int(ratio.roundedHalfUp))× more", .up)
        case 1...: ("\(percent)% more", .up)
        default: ("\(-percent)% less", .down)
        }
        self.init(label: "vs \(period)", value: value, trend: trend)
    }

    private init(label: String, value: String, trend: Trend) {
        self.label = label
        self.value = value
        self.trend = trend
    }
}

/// How the month compares with the one before, on Spending.
nonisolated struct MonthChange: Equatable, Sendable {
    /// "12% less" or "About the same". Nil when a percentage would mean nothing.
    let pill: String?
    /// "vs ₹12,300 by this day last month"
    let detail: String

    init(_ summary: Summary) {
        let base = summary.prevToDate ?? summary.prevTotal
        let before = summary.prevToDate == nil ? "in \(Labels.monthName(Months.shift(summary.month, by: -1)))" : "by this day last month"
        guard base > 0 else {
            pill = nil
            detail = "Nothing \(before) to compare with"
            return
        }
        guard summary.total >= 0 else {
            pill = nil
            detail = "\(Money.whole(base)) \(before)"
            return
        }
        let percent = Int((Double(summary.total - base) / Double(base) * 100).roundedHalfUp)
        pill = percent == 0 ? "About the same" : "\(Money.grouped(abs(percent)))% \(percent < 0 ? "less" : "more")"
        detail = "vs \(Money.whole(base)) \(before)"
    }
}

nonisolated extension Summary {
    var transactionCount: Int { byCategory.reduce(0) { $0 + $1.count } }
    /// Categories come biggest first, so this is nil when there are only refunds, or nothing.
    var topCategory: CategoryTotal? { byCategory.first { $0.total > 0 } }

    /// The figure on Home's Spending card, in paise: today's total this month, the daily average in any other.
    func dailyFigure(today: String) -> (paise: Double, caption: String) {
        let days = Days.totals(self, today: today)
        if month == Months.current(today) { return (Double(days.last ?? 0), "Today") }
        return (Double(total) / Double(max(1, days.count)), "Daily average")
    }
}

nonisolated extension Status {
    /// "2 spends · 1 order · 3 emails"
    var waitingLabel: String {
        [(reviewCount, "spend"), (unmatchedOrders, "order"), (unparsedCount, "email")]
            .filter { $0.0 > 0 }.map(Labels.plural).joined(separator: " · ")
    }
}
