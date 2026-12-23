/// The drawings in the asset catalogue.
nonisolated enum Art: String, CaseIterable {
    case food = "Food"
    case groceries = "Groceries"
    case home = "Home"
    case vehicle = "Vehicle"
    case fuel = "Fuel"
    case shopping = "Shopping"
    case health = "Health"
    case personal = "Personal"
    case drinks = "Drinks"
    case uncategorised = "Uncategorised"
    case wallet = "Wallet"

    private static let seeded: [String: Art] = [
        "🍜": .food, "🛒": .groceries, "🏠": .home, "🚗": .vehicle, "⛽": .fuel, "🛍": .shopping, "💊": .health, "👤": .personal, "🍺": .drinks,
    ]

    /// Only the seeded emoji have a drawing, so anyone who picks another icon sees the icon they picked: show the emoji when this is nil.
    init?(icon: String?) {
        guard let icon, !icon.isEmpty else {
            self = .uncategorised
            return
        }
        let plain = String(String.UnicodeScalarView(icon.unicodeScalars.filter { $0 != "\u{FE0F}" }))
        guard let art = Self.seeded[plain] else { return nil }
        self = art
    }

    /// Small tiles use the plain drawing; large ones and drawings without a tile have sparkles.
    func asset(sparkles: Bool = false) -> String { "Art/\(rawValue)\(sparkles ? "Sparkles" : "")" }
}
