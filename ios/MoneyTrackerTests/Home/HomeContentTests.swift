import Testing
@testable import MoneyTracker

struct HomeContentTests {
    private let october = LogicSamples.summary("2026-10", total: 500)
    private let september = LogicSamples.summary("2026-09", total: 900)

    @Test func keepsTheLastMonthWhileAnotherLoads() {
        var content = HomeContent()
        #expect(content.page == nil && !content.hasFailed("2026-10"))
        content.receive("2026-10", summary: october, recent: [LogicSamples.txn(1)])
        #expect(content.page?.month == "2026-10" && content.page?.summary == october && !content.hasFailed("2026-09"))
        content.receive("2026-09", summary: september, recent: [])
        #expect(content.page == .init(month: "2026-09", summary: september, recent: []))
    }

    @Test func aFailedReloadChangesNothing() {
        var content = HomeContent()
        content.receive("2026-10", summary: october, recent: [LogicSamples.txn(1)])
        let before = content
        content.receive("2026-10", summary: nil, recent: nil)
        #expect(content == before)
    }

    @Test func halfAReloadIsNotMixedWithWhatIsShown() {
        var content = HomeContent()
        content.receive("2026-10", summary: october, recent: [LogicSamples.txn(1)])
        let before = content
        content.receive("2026-10", summary: LogicSamples.summary("2026-10", total: 700), recent: nil)
        content.receive("2026-10", summary: nil, recent: [LogicSamples.txn(2)])
        #expect(content == before)
    }

    @Test func aFailedMonthIsForgottenOnceItLoads() {
        var content = HomeContent()
        content.receive("2026-10", summary: nil, recent: nil)
        #expect(content.hasFailed("2026-10") && content.page == nil)
        content.receive("2026-10", summary: october, recent: [])
        #expect(!content.hasFailed("2026-10"))
        content.receive("2026-09", summary: nil, recent: nil)
        #expect(content.hasFailed("2026-09") && !content.hasFailed("2026-10") && content.page?.month == "2026-10")
    }

    @Test func aMissingHalfIsShownAsFailedAndFilledLater() {
        var content = HomeContent()
        content.receive("2026-10", summary: october, recent: [LogicSamples.txn(1)])
        content.receive("2026-09", summary: september, recent: nil)
        #expect(content.page == .init(month: "2026-09", summary: september, recent: nil))
        content.receive("2026-09", summary: nil, recent: [])
        #expect(content.page == .init(month: "2026-09", summary: september, recent: []))
    }
}

struct TopCategoryTests {
    private func summary(_ rows: [Summary.CategoryTotal], reviews: Int = 0) -> Summary {
        var summary = LogicSamples.summary(total: rows.reduce(0) { $0 + $1.total }, byCategory: rows)
        summary.reviewCount = reviews
        return summary
    }

    @Test func leadsToItsCategory() throws {
        var food = LogicSamples.category(1, 7500)
        food.name = "food"
        food.icon = "🍜"
        let top = try #require(TopCategory(summary([food, LogicSamples.category(2, 2500)])))
        #expect(top.title == "Food" && top.icon == "🍜" && top.caption == "Top category" && top.share == "75%" && top.destination == .spending(.id(1)))
    }

    @Test func spendsWithoutACategoryLeadToReviewWhileSomethingWaitsThere() throws {
        let rows = [LogicSamples.category(nil, 1000)]
        let waiting = try #require(TopCategory(summary(rows, reviews: 1)))
        #expect(waiting.title == "No category" && waiting.caption == "Sort in Review" && waiting.destination == .review)
        let sorted = try #require(TopCategory(summary(rows)))
        #expect(sorted.caption == "Not sorted yet" && sorted.destination == .spending(.uncategorised))
    }

    @Test func saysWhyThereIsNone() {
        let refunds = summary([LogicSamples.category(1, -500)]), nothing = summary([])
        #expect(TopCategory(refunds) == nil && TopCategory(nothing) == nil)
        #expect(TopCategory.missing(refunds, isCurrentMonth: true) == "Only refunds so far")
        #expect(TopCategory.missing(refunds, isCurrentMonth: false) == "Only refunds")
        #expect(TopCategory.missing(nothing, isCurrentMonth: true) == "No spends yet")
        #expect(TopCategory.missing(nothing, isCurrentMonth: false) == "No spends")
    }
}
