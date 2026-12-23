import Testing
@testable import MoneyTracker

struct MoneyTests {
    /// Values printed by the web's `rupees`.
    @Test(arguments: [
        (0, "₹0"), (1, "₹0.01"), (10, "₹0.10"), (99, "₹0.99"), (100, "₹1"), (150, "₹1.50"), (99_999, "₹999.99"), (100_000, "₹1,000"),
        (9_999_999, "₹99,999.99"), (10_000_000, "₹1,00,000"), (11_307_250, "₹1,13,072.50"), (1_000_000_000, "₹1,00,00,000"),
        (123_456_789_012, "₹1,23,45,67,890.12"),
    ])
    func rupees(_ paise: Int, _ text: String) {
        #expect(Money.rupees(paise) == text)
    }

    @Test func signs() {
        #expect(Money.signedExact(-12_345) == "−₹123.45")
        #expect(Money.signedExact(12_345) == "₹123.45")
        #expect(Money.signed(123_456_700) == "₹12,34,567")
        #expect(Money.signed(-50_000) == "−₹500")
        #expect(Money.signed(-40) == "₹0")
        #expect(Money.whole(149) == "₹1")
        #expect(Money.whole(150) == "₹2")
    }

    /// Values printed by the web's `rupeesShort`, which rounds the binary value: 1,15,000 is just under ₹1.15L.
    @Test(arguments: [
        (0, "₹0"), (94_950, "₹950"), (99_990, "₹1000"), (100_000, "₹1.0k"), (112_500, "₹1.1k"), (125_000, "₹1.3k"), (999_960, "₹10.0k"),
        (1_250_000, "₹13k"), (9_999_900, "₹100k"), (10_000_000, "₹1.0L"), (11_500_000, "₹1.1L"), (12_500_000, "₹1.3L"), (125_000_000, "₹13L"),
        (-50_000, "₹-500"),
    ])
    func short(_ paise: Int, _ text: String) {
        #expect(Money.short(paise) == text)
    }

    /// Values printed by the web's `groupAmountInput`.
    @Test(arguments: [
        ("", ""), ("5", "5"), ("1234", "1,234"), ("113072.5", "1,13,072.5"), ("1,13,0725", "11,30,725"), ("12.", "12."), (".", "0."), (".5", "0.5"),
        ("12.345", "12.34"), ("1.2.3", "1.23"), ("007", "7"), ("0", "0"), ("₹ 1,234.50 only", "1,234.50"), ("-5", "5"), ("abc", ""), ("१२", ""),
        ("12345678901", "12,34,56,789"), ("1,00", "100"),
    ])
    func typing(_ raw: String, _ shown: String) {
        #expect(AmountInput.format(raw) == shown)
    }

    @Test func commaKeyIsADecimalPoint() {
        #expect(AmountInput.format("1,234,") == "1,234.")
        #expect(AmountInput.format("12.5,") == "12.5")
    }

    @Test(arguments: [
        ("1", 100), ("1,13,072.5", 11_307_250), ("0.29", 29), ("4.35", 435), ("1.1", 110), ("8.", 800), ("0.01", 1), ("1,234.56", 123_456), ("99,99,99,999.99", 99_999_999_999),
    ])
    func parsing(_ text: String, _ paise: Int) {
        #expect(AmountInput.paise(text) == paise)
    }

    @Test(arguments: ["", ".", "0", "0.", "0.00", "abc"])
    func noAmount(_ text: String) {
        #expect(AmountInput.paise(text) == nil)
    }

    @Test func everyPaiseSurvivesTheField() {
        #expect((1...100_100).allSatisfy { AmountInput.paise(AmountInput.text(paise: $0)) == $0 })
        #expect(AmountInput.text(paise: 12_350) == "123.5")
        #expect(AmountInput.text(paise: 10) == "0.1")
        #expect(AmountInput.text(paise: 10_000_000) == "1,00,000")
    }
}
