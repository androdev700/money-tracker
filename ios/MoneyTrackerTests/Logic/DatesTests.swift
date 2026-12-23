import Foundation
import Testing
@testable import MoneyTracker

struct DatesTests {
    let instant = LogicSamples.instant

    @Test func indiaChangesDayAtHalfPastSixUTC() {
        #expect(IST.today(instant("2026-10-13T18:29:59Z")) == "2026-10-13")
        #expect(IST.today(instant("2026-10-13T18:30:00Z")) == "2026-10-14")
        #expect(IST.serverDate(instant("2026-12-31T18:30:00Z")) == "2027-01-01T00:00")
        #expect(IST.serverDate(instant("2028-02-28T18:35:00Z")) == "2028-02-29T00:05")
    }

    @Test(arguments: ["2026-10-14T09:05", "2026-10-14T00:00", "2028-02-29T23:59", "2026-12-31T12:00"])
    func serverDatesSurviveThePicker(_ text: String) {
        #expect(IST.date(text).map(IST.serverDate) == text)
        #expect(IST.date(text + ":37").map(IST.serverDate) == text)
        #expect(IST.date(text.replacing("T", with: " ")).map(IST.serverDate) == text)
    }

    @Test func readsServerDatesAsIndianTime() {
        #expect(IST.date("2026-10-14T00:05") == instant("2026-10-13T18:35:00Z"))
        #expect(IST.date("2026-10-14") == instant("2026-10-13T18:30:00Z"))
        #expect(IST.date("nonsense") == nil)
    }

    @Test func movesDays() {
        #expect(IST.shiftDay("2026-01-01", by: -1) == "2025-12-31")
        #expect(IST.shiftDay("2028-02-28", by: 1) == "2028-02-29")
        #expect(IST.shiftDay("2026-02-28", by: 1) == "2026-03-01")
        #expect(IST.move("2026-10-14T09:05", to: "2026-10-13") == "2026-10-13T09:05")
    }

    @Test func months() {
        #expect(Months.current("2026-10-14") == "2026-10")
        #expect(Months.shift("2026-01", by: -1) == "2025-12")
        #expect(Months.shift("2026-12", by: 1) == "2027-01")
        #expect(Months.shift("2026-03", by: -27) == "2023-12")
        #expect(["2026-02", "2028-02", "2100-02", "2026-04", "2026-12"].map(Months.dayCount) == [28, 29, 28, 30, 31])
    }

    @Test(arguments: [("2026-09", "2026-09"), ("2026-10", "2026-10"), ("2026-11", "2026-10"), ("2026-13", "2026-10"), ("2026-9", "2026-10"), (nil, "2026-10")])
    func validMonth(_ month: String?, _ shown: String) {
        #expect(Months.valid(month, today: "2026-10-14") == shown)
    }

    @Test func todayAndYesterday() {
        #expect(Labels.day("2026-10-14", today: "2026-10-14") == "Today")
        #expect(Labels.day("2026-10-13", today: "2026-10-14") == "Yesterday")
        #expect(Labels.day("2026-10-12", today: "2026-10-14") == "Mon, 12 Oct")
        #expect(Labels.day("2026-10-15", today: "2026-10-14") == "Thu, 15 Oct")
        #expect(Labels.day("2026-12-31", today: "2027-01-01") == "Yesterday")
        #expect(Labels.day("2028-02-29", today: "2028-03-01") == "Yesterday")
        #expect(Labels.longDay("2026-10-13", today: "2026-10-14") == "Yesterday")
        #expect(Labels.longDay("2026-09-03", today: "2026-10-14") == "Thursday, 3 Sept")
    }

    /// Strings printed by the web's `Intl` calls.
    @Test func dateWording() {
        #expect(Labels.fullDate("2026-12-23") == "Wed, 23 Dec 2026")
        #expect(Labels.weekdayAndDay("2026-09-03") == "Thu, 3 Sept")
        #expect(Labels.shortDay("2026-01-02") == "2 Jan")
        #expect((20...26).map { Labels.weekdayLetter("2026-12-\($0)") }.joined() == "SMTWTFS")
        #expect(Labels.month("2026-09") == "September 2026")
        #expect(Labels.monthName("2026-09") == "September")
        #expect((1...12).map { Labels.shortMonthName(String(format: "2026-%02d", $0)) }
            == ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sept", "Oct", "Nov", "Dec"])
    }

    @Test(arguments: [
        ("2026-10-14T00:05:00", "12:05 am"), ("2026-10-14T09:41", "9:41 am"), ("2026-10-14 11:59:59", "11:59 am"), ("2026-10-14T12:01:00", "12:01 pm"),
        ("2026-10-14T23:30:00", "11:30 pm"), ("2026-10-14T12:00:00", ""), ("2026-10-14", ""),
    ])
    func time(_ text: String, _ shown: String) {
        #expect(Labels.time(text) == shown)
    }

    @Test(arguments: [
        ("2026-10-14T06:00:00Z", "just now"), ("2026-10-14T06:00:30Z", "just now"), ("2026-10-14T06:01:00Z", "1 min ago"), ("2026-10-14T06:59:59Z", "59 min ago"),
        ("2026-10-14T07:00:00Z", "1 h ago"), ("2026-10-15T05:59:59Z", "23 h ago"), ("2026-10-15T06:00:00Z", "14 Oct, 11:30 AM"), ("2026-10-14T05:59:00Z", "just now"),
    ])
    func ago(_ now: String, _ shown: String) {
        #expect(Labels.ago("2026-10-14T06:00:00.000Z", now: instant(now)) == shown)
    }

    @Test func agoFallsOnTheIndianDay() {
        #expect(Labels.ago("2026-09-02T19:00:00Z", now: instant("2026-10-14T06:00:00Z")) == "3 Sept, 12:30 AM")
    }

    @Test func plurals() {
        #expect([0, 1, 2].map { Labels.plural($0, "spend") } == ["0 spends", "1 spend", "2 spends"])
    }
}

@Suite(.serialized)
struct PhoneSettingsTests {
    @Test(arguments: ["America/Los_Angeles", "Pacific/Kiritimati", "UTC"])
    func anotherTimeZone(_ zone: String) {
        let before = NSTimeZone.default
        NSTimeZone.default = TimeZone(identifier: zone)!
        defer { NSTimeZone.default = before }
        let now = LogicSamples.instant("2026-12-31T19:00:00Z")
        #expect(DateFormatter().timeZone == TimeZone(identifier: zone))
        #expect(IST.serverDate(now) == "2027-01-01T00:30")
        #expect(IST.date("2027-01-01T00:30") == now)
        #expect(Labels.day("2026-12-31", today: IST.today(now)) == "Yesterday")
        #expect(Labels.ago("2026-12-30T18:45:00Z", now: now) == "31 Dec, 12:15 AM")
        #expect(Weeks.of("2027-01", today: IST.today(now))[0][0].date == "2026-12-26")
    }
}
