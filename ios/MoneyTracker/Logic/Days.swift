nonisolated extension [Summary.DayTotal] {
    func total(on day: String) -> Int { first { $0.day == day }?.total ?? 0 }
}

/// What happened on a day, counting the same transactions as the summary.
nonisolated struct DayActivity: Equatable, Sendable {
    struct Top: Equatable, Sendable {
        /// Nil for a spend without a category.
        let icon: String?
    }

    let purchases: Int
    let refunds: Int
    /// The category that drove the day's net total. Nil when nothing happened.
    let top: Top?

    init(day: String, txns: [Txn]) {
        let counted = txns.filter { $0.txnAt.hasPrefix(day) && $0.isCounted }
        var categories: [(id: Int?, icon: String?, total: Int)] = []
        for txn in counted {
            if let index = categories.firstIndex(where: { $0.id == txn.categoryId }) {
                categories[index].total += txn.signedPaise
            } else {
                categories.append((txn.categoryId, txn.categoryIcon, txn.signedPaise))
            }
        }
        let sign = categories.reduce(0) { $0 + $1.total } < 0 ? -1 : 1
        refunds = counted.count { $0.kind == .refund }
        purchases = counted.count - refunds
        top = categories.max { sign * $0.total < sign * $1.total }.map { Top(icon: $0.icon) }
    }

    /// "2 purchases, 1 refund"; empty when nothing is known about the day.
    var label: String {
        [purchases > 0 ? Labels.plural(purchases, "purchase") : nil, refunds > 0 ? Labels.plural(refunds, "refund") : nil]
            .compactMap(\.self).joined(separator: ", ")
    }
}

nonisolated enum Days {
    /// One total per day from the 1st, up to today or the month's end.
    static func totals(_ summary: Summary, today: String) -> [Int] {
        Weeks.of(summary.month, today: today).joined().filter(\.isSelectable).map { summary.byDay.total(on: $0.date) }
    }

    /// A day's or category's share of the month's net total. Nil when refunds make a percentage meaningless.
    static func share(_ total: Int, ofMonth monthTotal: Int) -> String? {
        guard total > 0, monthTotal > 0, total <= monthTotal else { return nil }
        let percent = Int((Double(total) / Double(monthTotal) * 100).roundedHalfUp)
        if percent == 0 { return "<1%" }
        if percent == 100, total < monthTotal { return ">99%" }
        return "\(percent)%"
    }

    /// The line under the selected day's total: "2 purchases · 14% of this month".
    static func detail(_ day: String, summary: Summary, txns: [Txn], today: String) -> String {
        let total = summary.byDay.total(on: day)
        let activity = DayActivity(day: day, txns: txns).label
        let month = summary.month == Months.current(today) ? "this month" : Labels.monthName(summary.month)
        let parts = [
            total < 0 ? "Net refund" : nil,
            activity.isEmpty ? nil : activity,
            share(total, ofMonth: summary.total).map { "\($0) of \(month)" },
        ].compactMap(\.self)
        return parts.isEmpty && total == 0 ? "No spends" : parts.joined(separator: " · ")
    }

    /// What VoiceOver says for a day in the chart.
    static func spoken(_ day: WeekDay, summary: Summary, txns: [Txn]) -> String {
        let date = Labels.weekdayAndDay(day.date)
        guard day.isSelectable else { return "\(date), \(day.inMonth ? "still to come" : "in another month")" }
        let total = summary.byDay.total(on: day.date)
        let amount = total < 0 ? "net refund of \(Money.signed(-total))" : Money.signed(total)
        let activity = DayActivity(day: day.date, txns: txns).label
        return [date, amount, activity.isEmpty && total == 0 ? "no spends" : activity].filter { !$0.isEmpty }.joined(separator: ", ")
    }
}

/// Bar heights in the week chart, in points.
nonisolated enum Bars {
    static let track = 120.0
    private static let minimum = 10.0
    private static let stub = 6.0
    private static let gap = 2.5

    /// The total a full-height bar stands for, one scale for the whole month so weeks compare. That is the biggest day,
    /// unless a few days (rent, a vehicle) tower over the rest: those go off the scale, with headroom above the others.
    static func scaleTop(_ totals: [Int]) -> Double {
        let spent = totals.filter { $0 > 0 }.sorted(by: >).map(Double.init)
        if spent.count >= 3 {
            for count in (1...max(1, spent.count / 4)).reversed() where spent[count - 1] > gap * spent[count] {
                return spent[count] * 1.25
            }
        }
        return spent.first ?? 1
    }

    /// Linear up to `top`; small days keep a visible bar.
    static func height(_ total: Int, top: Double) -> Double {
        total > 0 ? max(minimum, (min(1, Double(total) / top) * track).roundedHalfUp) : stub
    }

    /// Whether the bar gets the break that says it is taller than the chart.
    static func isOffScale(_ total: Int, top: Double) -> Bool { Double(total) > top }

    /// Heights from 0 to 1 for Home's line, from the 1st to today. A single day makes a flat line.
    static func sparkline(_ summary: Summary, today: String) -> [Double] {
        let values = Days.totals(summary, today: today).map { max(0, $0) }
        let top = scaleTop(values)
        let heights = values.map { min(1, Double($0) / top) }
        return heights.count > 1 ? heights : Array(repeating: heights.first ?? 0, count: 2)
    }
}
