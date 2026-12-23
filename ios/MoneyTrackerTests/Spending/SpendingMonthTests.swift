import Testing
@testable import MoneyTracker

struct SpendingMonthTests {
    // Weeks of 14 October: 1–7 and 8–14.
    private let october = SpendingMonth(
        summary: LogicSamples.summary(
            total: 31_000, byCategory: [LogicSamples.category(1, 30_000), LogicSamples.category(nil, 1_000)],
            byDay: [LogicSamples.october("02", 1_000), LogicSamples.october("09", 20_000), LogicSamples.october("13", -5_000), LogicSamples.october("14", 15_000)]
        ),
        txns: [
            LogicSamples.txn(4, at: "2026-10-14T20:00", paise: 15_000),
            LogicSamples.txn(3, at: "2026-10-13T09:00", paise: 5_000, kind: .refund),
            LogicSamples.txn(2, at: "2026-10-09T10:00", paise: 20_000),
            LogicSamples.txn(1, at: "2026-10-02T10:00", paise: 1_000, category: nil, icon: nil),
        ],
        today: LogicSamples.today
    )

    @Test func opensOnTodayAndKeepsAPickedDay() {
        #expect(october.resolve(nil) == "2026-10-14")
        #expect(october.resolve("2026-10-09") == "2026-10-09")
        #expect(october.resolve("2026-10-15") == "2026-10-14", "still to come")
        #expect(october.resolve("2026-09-30") == "2026-10-14", "another month")
    }

    @Test func weeksAreCountedFromTheEnd() {
        #expect(october.weeks.map(\.id) == [1, 0])
        #expect(october.weekIndex(of: "2026-10-07") == 0)
        #expect(october.weekIndex(of: "2026-10-08") == 1)
        #expect(october.weeks[1].slot(of: "2026-10-09") == 1)
        #expect(october.weeks[1].slot(of: "2026-10-02") == nil)
    }

    @Test func pagingLandsOnTheNearestDayWithSpendsAndStopsAtTheEdges() {
        #expect(october.day(inWeek: 0, from: "2026-10-14") == "2026-10-02")
        #expect(october.day(inWeek: 1, from: "2026-10-02") == "2026-10-09")
        #expect(october.day(inWeek: 1, from: "2026-10-07") == "2026-10-14")
        #expect(october.day(inWeek: -1, from: "2026-10-02") == nil)
        #expect(october.day(inWeek: 2, from: "2026-10-14") == nil)
    }

    @Test func barsCarryTheirFigures() {
        let bars = october.weeks[1].bars
        #expect(bars.map(\.total) == [0, 20_000, 0, 0, 0, -5_000, 15_000])
        #expect(bars[1].height == Bars.track)
        #expect(bars.allSatisfy { !$0.isOffScale })
        #expect(bars[5].label == "Tue, 13 Oct, net refund of ₹50, 1 refund")
        #expect(bars[0].label == "Thu, 8 Oct, ₹0, no spends")
    }

    @Test func listsADayAndACategory() {
        #expect(october.purchases(on: "2026-10-13").map(\.id) == [3])
        #expect(october.purchases(on: "2026-10-12").isEmpty)
        #expect(october.spends(in: .id(1)).map(\.id) == [4, 3, 2])
        #expect(october.spends(in: .uncategorised).map(\.id) == [1])
        #expect(october.total(of: .uncategorised)?.total == 1_000)
        #expect(october.total(of: .id(9)) == nil)
    }

    @Test func aMonthWithoutSpendsOpensOnItsLastDay() {
        let september = SpendingMonth(summary: LogicSamples.summary("2026-09"), txns: [], today: LogicSamples.today)
        #expect(september.resolve(nil) == "2026-09-30")
        #expect(!september.isCurrent)
        #expect(september.day(inWeek: 0, from: "2026-09-30") == "2026-09-02")
    }
}
