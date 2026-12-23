import Foundation

/// Rupees from paise, with Indian grouping. `−` is a true minus sign, as on the web.
nonisolated enum Money {
    /// "₹1,13,072.50", without paise when there are none. For amounts that are never negative.
    static func rupees(_ paise: Int) -> String {
        let size = paise.magnitude
        let fraction = size % 100 == 0 ? "" : String(format: ".%02d", Int(size % 100))
        return "₹\(paise < 0 ? "-" : "")\(grouped(Int(size / 100)))\(fraction)"
    }

    /// "−₹1,13,072.50"
    static func signedExact(_ paise: Int) -> String { (paise < 0 ? "−" : "") + rupees(abs(paise)) }

    /// "₹1,13,073", for totals, where paise are noise.
    static func whole(_ paise: Int) -> String { "₹\(grouped(Int((Double(paise) / 100).roundedHalfUp)))" }

    /// "−₹1,13,073", for totals that refunds can push below zero.
    static func signed(_ paise: Int) -> String { signed(Double(paise)) }

    /// For a daily average, which is rarely a whole number of paise.
    static func signed(_ paise: Double) -> String {
        "\((paise / 100).roundedHalfUp < 0 ? "−" : "")₹\(grouped(Int((abs(paise) / 100).roundedHalfUp)))"
    }

    /// "₹950", "₹1.1k", "₹25k", "₹1.1L" or "₹12L"
    static func short(_ paise: Int) -> String {
        let rupees = Double(paise) / 100
        if rupees >= 1e5 { return "₹\(fixed(rupees / 1e5, digits: rupees >= 1e6 ? 0 : 1))L" }
        if rupees >= 1e3 { return "₹\(fixed(rupees / 1e3, digits: rupees >= 1e4 ? 0 : 1))k" }
        return "₹\(Int(rupees.roundedHalfUp))"
    }

    /// 1234567 -> "12,34,567"
    static func grouped(_ number: Int) -> String {
        var rest = String(number.magnitude)
        var groups = [String(rest.suffix(3))]
        rest = String(rest.dropLast(3))
        while !rest.isEmpty {
            groups.insert(String(rest.suffix(2)), at: 0)
            rest = String(rest.dropLast(2))
        }
        return (number < 0 ? "-" : "") + groups.joined(separator: ",")
    }

    /// JavaScript's `toFixed`: it rounds an exact half up, where `%f` rounds it to even.
    private static func fixed(_ value: Double, digits: Int) -> String {
        let halves = value * (digits == 0 ? 2 : 4)
        let isHalf = halves.rounded() == halves && halves.truncatingRemainder(dividingBy: 2) != 0
        return String(format: "%.\(digits)f", isHalf ? value.nextUp : value)
    }
}

nonisolated extension Double {
    /// JavaScript's `Math.round`: halves go up, also below zero.
    var roundedHalfUp: Double {
        let floor = rounded(.down)
        return self - floor >= 0.5 ? floor + 1 : floor
    }
}

/// The editor's amount field.
nonisolated enum AmountInput {
    /// Groups what is typed: "113072.5" -> "1,13,072.5". Keeps a trailing "." while typing.
    static func format(_ raw: String) -> String {
        // The number pad types "," for "." in some regions, and grouping never leaves one at the end.
        let typed = raw.hasSuffix(",") ? raw.dropLast() + "." : raw
        let parts = typed.filter { "0123456789.".contains($0) }.split(separator: ".", omittingEmptySubsequences: false)
        let rupees = parts[0].isEmpty ? "" : Money.grouped(Int(parts[0].prefix(9))!)
        guard parts.count > 1 else { return rupees }
        return "\(rupees.isEmpty ? "0" : rupees).\(parts.dropFirst().joined().prefix(2))"
    }

    /// The field's text for a saved amount: 12350 -> "123.5"
    static func text(paise: Int) -> String { format("\(Decimal(paise) / 100)") }

    /// Nil when there is no amount above zero to save.
    static func paise(_ text: String) -> Int? {
        let parts = format(text).filter { $0 != "," }.split(separator: ".", omittingEmptySubsequences: false)
        let fraction = parts.count > 1 ? parts[1] : ""
        guard let rupees = Int(parts[0]), let extra = Int((fraction + "00").prefix(2)) else { return nil }
        let paise = rupees * 100 + extra
        return paise > 0 ? paise : nil
    }
}
