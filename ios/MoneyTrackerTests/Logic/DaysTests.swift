import Testing
@testable import MoneyTracker

struct DaysTests {
    let today = LogicSamples.today
    let day = "2026-10-13"
    let on = LogicSamples.october

    @Test func totalsRunFromTheFirstToToday() {
        let totals = Days.totals(LogicSamples.summary(byDay: [on("02", 500), on("14", -200)]), today: today)
        #expect(totals.count == 14)
        #expect([totals[0], totals[1], totals[13]] == [0, 500, -200])
    }

    @Test func totalsCoverAPastMonthAndNoneOfAFutureOne() {
        #expect(Days.totals(LogicSamples.summary("2026-09"), today: today).count == 30)
        #expect(Days.totals(LogicSamples.summary("2028-02"), today: "2028-03-01").count == 29)
        #expect(Days.totals(LogicSamples.summary("2026-11"), today: today).isEmpty)
    }

    @Test func activityIgnoresWhatDoesNotCount() {
        let activity = DayActivity(day: day, txns: [
            LogicSamples.txn(), LogicSamples.txn(kind: .excluded), LogicSamples.txn(duplicateOf: 7), LogicSamples.txn(at: "2026-10-12T10:00"),
        ])
        #expect(activity.label == "1 purchase")
    }

    @Test func activityNetsRefundsOff() {
        let activity = DayActivity(day: day, txns: [
            LogicSamples.txn(paise: 90_000, category: 2, icon: "🛒"),
            LogicSamples.txn(paise: 85_000, kind: .refund, category: 2, icon: "🛒"),
            LogicSamples.txn(),
        ])
        #expect(activity.label == "2 purchases, 1 refund")
        #expect(activity.top == .init(icon: "🍜"))
    }

    @Test func activityNamesTheRefundedCategoryOnANetRefundDay() {
        let activity = DayActivity(day: day, txns: [LogicSamples.txn(), LogicSamples.txn(paise: 90_000, kind: .refund, category: 2, icon: "🛒")])
        #expect(activity.top == .init(icon: "🛒"))
    }

    @Test func activityTellsUncategorisedFromNothing() {
        #expect(DayActivity(day: day, txns: [LogicSamples.txn(category: nil, icon: nil)]).top == .init(icon: nil))
        let nothing = DayActivity(day: day, txns: [])
        #expect(nothing.top == nil)
        #expect(nothing.label == "")
    }

    @Test func shareRoundsWithoutClaimingNoneOrAll() {
        #expect(Days.share(3, ofMonth: 100) == "3%")
        #expect(Days.share(1, ofMonth: 1000) == "<1%")
        #expect(Days.share(999, ofMonth: 1000) == ">99%")
        #expect(Days.share(1000, ofMonth: 1000) == "100%")
    }

    @Test(arguments: [(100, 0), (100, -500), (-100, 500), (0, 500), (600, 500)])
    func shareHasNoAnswerWhenRefundsBreakTheMaths(_ total: Int, _ month: Int) {
        #expect(Days.share(total, ofMonth: month) == nil)
    }

    @Test func detailLine() {
        let summary = LogicSamples.summary(total: 40_000, byDay: [on("12", -500), on("13", 10_000)])
        #expect(Days.detail(day, summary: summary, txns: [LogicSamples.txn()], today: today) == "1 purchase · 25% of this month")
        #expect(Days.detail(day, summary: summary, txns: [LogicSamples.txn()], today: "2026-11-01") == "1 purchase · 25% of October")
        #expect(Days.detail("2026-10-12", summary: summary, txns: [], today: today) == "Net refund")
        #expect(Days.detail("2026-10-11", summary: summary, txns: [], today: today) == "No spends")
    }

    @Test func detailOnADayThatCancelsOut() {
        let txns = [LogicSamples.txn(), LogicSamples.txn(kind: .refund)]
        #expect(Days.detail(day, summary: LogicSamples.summary(), txns: txns, today: today) == "1 purchase, 1 refund")
    }

    @Test func spokenDay() {
        let summary = LogicSamples.summary(byDay: [on("12", -50_000), on("13", 10_000)])
        let week = Weeks.of("2026-10", today: today)[1]
        #expect(Days.spoken(week[5], summary: summary, txns: [LogicSamples.txn()]) == "Tue, 13 Oct, ₹100, 1 purchase")
        #expect(Days.spoken(week[4], summary: summary, txns: []) == "Mon, 12 Oct, net refund of ₹500")
        #expect(Days.spoken(week[3], summary: summary, txns: []) == "Sun, 11 Oct, ₹0, no spends")
        let other = WeekDay(date: "2026-09-30", inMonth: false, isFuture: false)
        #expect(Days.spoken(other, summary: summary, txns: []) == "Wed, 30 Sept, in another month")
        let later = WeekDay(date: "2026-10-15", inMonth: true, isFuture: true)
        #expect(Days.spoken(later, summary: summary, txns: []) == "Thu, 15 Oct, still to come")
    }

    @Test func barHeights() {
        #expect(Bars.height(1000, top: 1000) == Bars.track)
        #expect(Bars.height(500, top: 1000) == Bars.track / 2)
        #expect(Bars.height(1, top: 1000) == 10)
        #expect(Bars.height(0, top: 1000) == 6)
        #expect(Bars.height(-500, top: 1000) == 6)
    }

    @Test func scaleIsTheBiggestDay() {
        #expect(Bars.scaleTop([200, 100, 0, -50, 150]) == 200)
        #expect(Bars.scaleTop([]) == 1)
    }

    @Test func rentSizedDaysGoOffTheScale() {
        let usual = [900, 1000, 400, 300, 500, 600, 800]
        #expect(Bars.scaleTop([52_000] + usual) == 1250)
        #expect(Bars.scaleTop([52_000, 48_000] + usual) == 1250)
        #expect(Bars.height(52_000, top: 1250) == Bars.track)
        #expect(Bars.height(1000, top: 1250) == Bars.track * 0.8)
        #expect(Bars.isOffScale(52_000, top: 1250))
        #expect(!Bars.isOffScale(1250, top: 1250))
    }

    @Test func scaleNeedsThreeDays() {
        #expect(Bars.scaleTop([52_000, 300]) == 52_000)
        #expect(Bars.scaleTop([52_000, 300, 400]) == 500)
    }

    @Test func sparkline() {
        #expect(Bars.sparkline(LogicSamples.summary(byDay: [on("01", 100), on("02", -50), on("03", 50)]), today: "2026-10-03") == [1, 0, 0.5])
        #expect(Bars.sparkline(LogicSamples.summary(byDay: [on("01", 100)]), today: "2026-10-01") == [1, 1])
        #expect(Bars.sparkline(LogicSamples.summary("2026-09"), today: today) == Array(repeating: 0, count: 30))
    }

    @Test func activityGroupsByDay() {
        let groups = DayGroup.groups([
            LogicSamples.txn(1, at: "2026-10-14T00:05:00", paise: 25_050),
            LogicSamples.txn(2, at: "2026-10-13T23:59:00"),
            LogicSamples.txn(3, at: "2026-10-13T10:00:00", paise: 30_000, kind: .refund),
            LogicSamples.txn(4, at: "2026-10-13T09:00:00", duplicateOf: 2),
            LogicSamples.txn(5, at: "2026-10-12T12:00:00", kind: .excluded),
        ])
        #expect(groups.map(\.day) == ["2026-10-14", "2026-10-13", "2026-10-12"])
        #expect(groups.map { $0.txns.map(\.id) } == [[1], [2, 3, 4], [5]])
        #expect(groups.map(\.total) == [25_050, -20_000, nil])
        #expect(groups.flatMap(\.txns).netTotal == 5_050)
        #expect(DayGroup.groups([]).isEmpty)
    }
}
