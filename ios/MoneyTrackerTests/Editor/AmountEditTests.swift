import Testing
@testable import MoneyTracker

@MainActor
struct AmountEditTests {
    /// "|" marks the cursor, and "[" and "]" what is selected.
    private func edit(_ field: String, _ typed: String) -> String {
        let characters = Array(field)
        let start = characters.firstIndex { "|[".contains($0) }!
        let end = characters.firstIndex(of: "]").map { $0 - 1 } ?? start
        let edit = AmountEdit(field.filter { !"|[]".contains($0) }, replacing: start..<end, with: typed)
        var text = edit.text
        text.insert("|", at: text.index(text.startIndex, offsetBy: edit.cursor))
        return text
    }

    @Test func typingAtTheEnd() {
        var field = "|"
        for (key, expected) in zip("113072.5", ["1|", "11|", "113|", "1,130|", "11,307|", "1,13,072|", "1,13,072.|", "1,13,072.5|"]) {
            field = edit(field, String(key))
            #expect(field == expected)
        }
        #expect(edit("|", ".") == "0.|" && edit("|", ",") == "0.|" && edit("0|", "5") == "5|" && edit("1|", "५") == "15|")
    }

    @Test func typingInTheMiddleKeepsTheCursorThere() {
        #expect(edit("1,|234", "9") == "19,|234")
        #expect(edit("1,2|34.50", "9") == "12,9|34.50")
        #expect(edit("|1,234", "9") == "9|1,234")
        #expect(edit("12|34", ".") == "12.|34")
    }

    @Test func deleting() {
        #expect(edit("1,2[3]4", "") == "12|4")
        #expect(edit("1[,]234", "") == "|234")
        #expect(edit("1,13[,]072.5", "") == "11,|072.5")
        #expect(edit("12[.]34", "") == "1,2|34")
        #expect(edit("[1,234.5]", "") == "|")
        #expect(edit("[1],000", "") == "|0")
    }

    @Test func nothingIsPushedOut() {
        #expect(edit("1|2,34,56,789", "5") == "1|2,34,56,789")
        #expect(edit("10.|25", "5") == "10.|25")
        #expect(edit("10.2|5", ".") == "10.2|5")
        #expect(edit("10.[2]5", "7") == "10.7|5")
    }

    @Test func pasting() {
        #expect(edit("|", "₹1,13,072.50") == "1,13,072.50|")
        #expect(edit("[500]", " 2499.999 ") == "2,499.99|")
        #expect(edit("5|", "abc") == "5|")
    }
}
