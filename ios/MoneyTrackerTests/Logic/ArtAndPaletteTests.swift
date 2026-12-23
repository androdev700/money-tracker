import Testing
@testable import MoneyTracker

struct ArtAndPaletteTests {
    @Test func everySeededIconHasItsOwnDrawing() {
        let icons = ["🍜", "🛒", "🏠", "🚗", "⛽", "🛍️", "💊", "👤", "🍺"]
        #expect(icons.map { Art(icon: $0) } == [.food, .groceries, .home, .vehicle, .fuel, .shopping, .health, .personal, .drinks])
    }

    @Test func ignoresTheVariationSelector() {
        #expect(Art(icon: "\u{1F6CD}") == .shopping)
        #expect(Art(icon: "\u{1F6CD}\u{FE0F}") == .shopping)
        #expect(Art(icon: "\u{26FD}\u{FE0F}") == .fuel)
    }

    @Test func drawsTheQuestionTagWithoutAnIcon() {
        #expect(Art(icon: nil) == .uncategorised)
        #expect(Art(icon: "") == .uncategorised)
    }

    @Test(arguments: ["🏡", "🍕", "🛵", "❔", "⇄", "food", "Food", "Wallet"])
    func leavesAnyOtherIconToItsEmoji(_ icon: String) {
        #expect(Art(icon: icon) == nil)
    }

    @Test func assetNames() {
        #expect(Art.food.asset() == "Art/Food")
        #expect(Art.food.asset(sparkles: true) == "Art/FoodSparkles")
        #expect(Art.wallet.asset() == "Art/Wallet")
    }

    /// Values printed by the web's `nextColour`.
    @Test func nextColourIsTheLeastLikeAnyInUse() {
        #expect(Palette.next(used: []) == "#d9443f")
        #expect(Palette.next(used: ["#d9443f"]) == "#3b7ddd")
        #expect(Palette.next(used: ["#D9443F", "#1B8AA6"]) == "#9a5bcf")
        #expect(Palette.next(used: Palette.colours.map(\.hex)) == "#d9443f")
    }

    @Test func optionsKeepAColourOutsideThePalette() {
        #expect(Palette.options(current: "#3b7ddd") == Palette.colours)
        #expect(Palette.options(current: "#123456").first == .init(name: "Current", hex: "#123456"))
        #expect(Palette.options(current: "#123456").count == Palette.colours.count + 1)
    }
}
