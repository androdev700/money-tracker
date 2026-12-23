/// The colours a category can be given.
nonisolated enum Palette {
    struct Colour: Hashable, Sendable {
        let name: String
        let hex: String
    }

    static let colours = [
        Colour(name: "Red", hex: "#d9443f"),
        Colour(name: "Orange", hex: "#dd6420"),
        Colour(name: "Amber", hex: "#b9800f"),
        Colour(name: "Olive", hex: "#8a8a1f"),
        Colour(name: "Green", hex: "#3f9447"),
        Colour(name: "Teal", hex: "#1b8aa6"),
        Colour(name: "Blue", hex: "#3b7ddd"),
        Colour(name: "Indigo", hex: "#6a6ae0"),
        Colour(name: "Purple", hex: "#9a5bcf"),
        Colour(name: "Pink", hex: "#cf4d92"),
        Colour(name: "Brown", hex: "#a06a45"),
    ]

    /// The palette colour least like any in use; the seeded categories have colours of their own, close to some of these.
    static func next(used: [String]) -> String {
        let inUse = used.compactMap(rgb)
        let gap = { (colour: Colour) in inUse.map { distance($0, rgb(colour.hex)!) }.min() ?? 0 }
        return colours.dropFirst().reduce(colours[0]) { gap($1) > gap($0) ? $1 : $0 }.hex
    }

    /// The palette, led by the category's own colour when it is not in it.
    static func options(current: String) -> [Colour] {
        colours.contains { $0.hex == current } ? colours : [Colour(name: "Current", hex: current)] + colours
    }

    private static func rgb(_ hex: String) -> [Int]? {
        guard hex.count == 7, let value = Int(hex.dropFirst(), radix: 16) else { return nil }
        return [value >> 16, value >> 8 & 0xFF, value & 0xFF]
    }

    private static func distance(_ a: [Int], _ b: [Int]) -> Int { zip(a, b).reduce(0) { $0 + ($1.0 - $1.1) * ($1.0 - $1.1) } }
}
