import Testing
@testable import MoneyTracker

struct MonthFiguresTests {
    let today = LogicSamples.today

    /// Values printed by the web's `comparison` for the same month.
    @Test(arguments: [
        (112_000, 100_000, "vs 1–14 Sept", "12% more", Comparison.Trend.up),
        (88_000, 100_000, "vs 1–14 Sept", "12% less", .down),
        (100_400, 100_000, "vs 1–14 Sept", "About equal", .level),
        (0, 100_000, "vs 1–14 Sept", "100% less", .down),
        (1_000_000, 100_000, "vs 1–14 Sept", "10× more", .up),
        (-50_000, 100_000, "vs 1–14 Sept", "₹1.5k less", .down),
        (100_000, 0, "1–14 Sept", "No spends", .level),
        (100_000, -100, "1–14 Sept", "Net refund", .level),
    ])
    func comparison(_ total: Int, _ previous: Int, _ label: String, _ value: String, _ trend: Comparison.Trend) {
        let compared = Comparison(LogicSamples.summary(total: total, prevToDate: previous), today: today)
        #expect(compared.label == label)
        #expect(compared.value == value)
        #expect(compared.trend == trend)
    }

    @Test func comparisonPeriod() {
        let label = { (month: String, prevToDate: Int?, today: String) in
            Comparison(LogicSamples.summary(month, prevTotal: 100, prevToDate: prevToDate), today: today).label
        }
        #expect(label("2026-10", 100, "2026-10-01") == "vs 1 Sept")
        #expect(label("2026-03", 100, "2026-03-31") == "vs 1–28 Feb")
        #expect(label("2028-03", 100, "2028-03-31") == "vs 1–29 Feb")
        #expect(label("2027-01", 100, "2027-01-05") == "vs 1–5 Dec")
        #expect(label("2026-01", nil, today) == "vs December")
    }

    @Test func monthChange() {
        let change = { (total: Int, prevTotal: Int, prevToDate: Int?) in
            MonthChange(LogicSamples.summary(total: total, prevTotal: prevTotal, prevToDate: prevToDate))
        }
        #expect(change(88_000, 0, 100_000).pill == "12% less")
        #expect(change(88_000, 0, 100_000).detail == "vs ₹1,000 by this day last month")
        #expect(change(100_000, 100_000, nil).pill == "About the same")
        #expect(change(100_000, 100_000, nil).detail == "vs ₹1,000 in September")
        #expect(change(12_500_000, 100_000, nil).pill == "12,400% more")
        #expect(change(-100, 100_000, nil).pill == nil)
        #expect(change(-100, 100_000, nil).detail == "₹1,000 in September")
        #expect(change(100, 0, 0).detail == "Nothing by this day last month to compare with")
        #expect(change(100, 0, nil).detail == "Nothing in September to compare with")
    }

    @Test func dailyFigure() {
        let october = LogicSamples.summary(total: 700, byDay: [LogicSamples.october("13", 500), LogicSamples.october("14", 200)])
        #expect(october.dailyFigure(today: today) == (200, "Today"))
        #expect(october.dailyFigure(today: "2026-10-15") == (0, "Today"))
        #expect(LogicSamples.summary("2026-09", total: 300_000).dailyFigure(today: today) == (10_000, "Daily average"))
        #expect(Money.signed(LogicSamples.summary("2026-09", total: 100_000).dailyFigure(today: today).paise) == "₹33")
        #expect(LogicSamples.summary("2026-09").dailyFigure(today: today) == (0, "Daily average"))
    }

    @Test func topCategory() {
        let figures = LogicSamples.summary(byCategory: [LogicSamples.category(nil, 500, count: 3), LogicSamples.category(1, -200)])
        #expect(figures.topCategory == figures.byCategory[0])
        #expect(figures.transactionCount == 4)
        #expect(LogicSamples.summary(byCategory: [LogicSamples.category(1, -200)]).topCategory == nil)
        #expect(LogicSamples.summary().topCategory == nil)
    }

    @Test func waitingLabel() {
        let status = { (reviews: Int, orders: Int, emails: Int) in
            Status(syncing: false, gmail: .init(configured: false, user: "", label: ""), ollama: .init(enabled: false, available: false, model: ""),
                   reviewCount: reviews, unparsedCount: emails, unmatchedOrders: orders).waitingLabel
        }
        #expect(status(2, 1, 3) == "2 spends · 1 order · 3 emails")
        #expect(status(0, 0, 1) == "1 email")
        #expect(status(0, 0, 0) == "")
    }
}
