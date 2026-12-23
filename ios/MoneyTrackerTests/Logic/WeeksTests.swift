import Testing
@testable import MoneyTracker

struct WeeksTests {
    let today = LogicSamples.today
    let on = LogicSamples.october

    @Test func endsOnTodayInTheCurrentMonth() {
        let weeks = Weeks.of("2026-10", today: "2026-10-17")
        #expect(weeks.count == 3)
        #expect(weeks[2].map(\.date) == ["2026-10-11", "2026-10-12", "2026-10-13", "2026-10-14", "2026-10-15", "2026-10-16", "2026-10-17"])
        #expect(weeks.joined().allSatisfy { !$0.isFuture })
    }

    @Test func padsBeforeTheFirst() {
        let week = Weeks.of("2026-10", today: "2026-10-02")[0]
        #expect(week.map(\.date) == ["2026-09-26", "2026-09-27", "2026-09-28", "2026-09-29", "2026-09-30", "2026-10-01", "2026-10-02"])
        #expect(week.map(\.inMonth) == [false, false, false, false, false, true, true])
    }

    @Test func onTheFirstShowsOneWeek() {
        let weeks = Weeks.of("2026-10", today: "2026-10-01")
        #expect(weeks.count == 1)
        #expect(weeks[0].filter(\.isSelectable).map(\.date) == ["2026-10-01"])
    }

    @Test func endsAPastMonthOnItsLastDay() {
        let weeks = Weeks.of("2026-09", today: today)
        #expect(weeks.count == 5)
        #expect(weeks.last?.last?.date == "2026-09-30")
    }

    @Test func marksAMonthStillToComeAsFuture() {
        #expect(Weeks.of("2027-02", today: today).joined().allSatisfy { $0.inMonth && $0.isFuture })
    }

    @Test func crossesYearsAndLeapDays() {
        #expect(Weeks.of("2026-01", today: today)[0][0].date == "2025-12-28")
        #expect(Weeks.of("2028-02", today: today).joined().filter(\.inMonth).count == 29)
    }

    @Test func defaultDay() {
        #expect(Weeks.defaultDay("2026-10", byDay: [on("02", 500)], today: today) == today)
        #expect(Weeks.defaultDay("2026-02", byDay: [], today: today) == "2026-02-28")
        #expect(Weeks.defaultDay("2028-02", byDay: [.init(day: "2028-02-03", total: -500)], today: "2028-03-01") == "2028-02-29")
        let september = [("21", 900), ("28", -500), ("03", 100)].map { Summary.DayTotal(day: "2026-09-\($0.0)", total: $0.1) }
        #expect(Weeks.defaultDay("2026-09", byDay: september, today: today) == "2026-09-21")
    }

    @Test func resolveDayKeepsASelectableDay() {
        #expect(Weeks.resolveDay("2026-10", day: "2026-10-03", byDay: [], today: today) == "2026-10-03")
    }

    @Test(arguments: [nil, "2026-10-15", "2026-09-30", "nonsense"])
    func resolveDayFallsBack(_ day: String?) {
        #expect(Weeks.resolveDay("2026-10", day: day, byDay: [], today: today) == today)
    }

    @Test func pagingPrefersTheNearestActiveDay() {
        let second = Weeks.of("2026-10", today: today)[1]
        #expect(Weeks.day(in: second, nearest: 3, byDay: [on("09", 100), on("14", 100)]) == "2026-10-09")
        #expect(Weeks.day(in: second, nearest: 3, byDay: [on("09", 100), on("12", -100)]) == "2026-10-12")
    }

    @Test func pagingKeepsTheWeekdayInAQuietWeek() {
        #expect(Weeks.day(in: Weeks.of("2026-10", today: today)[0], nearest: 3, byDay: []) == "2026-10-04")
        #expect(Weeks.day(in: Weeks.of("2026-09", today: today)[0], nearest: 3, byDay: []) == "2026-09-01")
    }

    @Test func pagingStopsAtAWeekStillToCome() {
        #expect(Weeks.day(in: Weeks.of("2026-11", today: today)[1], nearest: 3, byDay: []) == nil)
        #expect(Weeks.day(in: [], nearest: 3, byDay: []) == nil)
    }

    @Test func pageLeadsToTheWeeksBesideIt() {
        let summary = LogicSamples.summary(byDay: [on("02", 500), on("14", 100)])
        let last = WeekPage(summary: summary, day: "2026-10-14", today: today)
        #expect(last.days.last?.date == today)
        #expect(last.slot == 6)
        #expect(last.previousDay == "2026-10-02")
        #expect(last.nextDay == nil)
        let first = WeekPage(summary: summary, day: "2026-10-02", today: today)
        #expect(first.previousDay == nil)
        #expect(first.nextDay == today)
    }

    @Test func rangeStaysInsideTheMonth() {
        let october = Weeks.of("2026-10", today: today)
        #expect(Weeks.range(october[0]) == "1 – 7 Oct")
        #expect(Weeks.range(october[1]) == "8 – 14 Oct")
        #expect(Weeks.range(Weeks.of("2026-09", today: today)[0]) == "1 – 2 Sept")
        #expect(Weeks.range(Weeks.of("2028-02", today: today)[0]) == "1 Feb")
    }
}
