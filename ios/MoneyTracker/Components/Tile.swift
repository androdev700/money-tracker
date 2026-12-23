import SwiftUI

/// A category's drawing, or its emoji, on a tint of its colour.
struct Tile: View {
    enum Size {
        case small, regular, large, extraLarge

        fileprivate var side: CGFloat {
            switch self {
            case .small: 32
            case .regular: 44
            case .large: 64
            case .extraLarge: 96
            }
        }

        fileprivate var art: CGFloat {
            switch self {
            case .small: 28
            case .regular: 38
            case .large: 56
            case .extraLarge: 80
            }
        }
    }

    let icon: String?
    let color: String?
    var size = Size.regular
    var isRound = false

    init(icon: String?, color: String?, size: Size = .regular, isRound: Bool = false) {
        self.icon = icon
        self.color = color
        self.size = size
        self.isRound = isRound
    }

    /// Something that is not a spend has arrows instead of its category.
    init(_ txn: Txn, size: Size = .regular) {
        let isSpend = txn.kind != .excluded
        self.init(icon: isSpend ? txn.categoryIcon : "⇄", color: isSpend ? txn.categoryColor : nil, size: size)
    }

    var body: some View {
        Group {
            if let art = Art(icon: icon) {
                Image(art.asset(sparkles: size == .extraLarge)).resizable().scaledToFit().frame(width: size.art)
            } else {
                Text(icon ?? "").font(.system(size: size.side * 0.62)).fixedSize()
            }
        }
        .foregroundStyle(.ink)
        .frame(width: size.side, height: size.side)
        .background(Color.tint(color), in: .rect(cornerRadius: size.side * (isRound ? 0.5 : Radius.tileShare)))
        .accessibilityHidden(true)
    }
}

/// The same drawing or emoji without a tile.
struct Illustration: View {
    private enum Picture: Hashable { case art(Art), emoji(String) }

    private let picture: Picture
    private let width: CGFloat
    private let sparkles: Bool
    private let popsIn: Bool

    /// nil is the drawing for "Uncategorised".
    init(icon: String?, width: CGFloat = 96, sparkles: Bool = true, popsIn: Bool = false) {
        self.init(Art(icon: icon).map(Picture.art) ?? .emoji(icon ?? ""), width, sparkles, popsIn)
    }

    init(_ art: Art, width: CGFloat = 96, sparkles: Bool = true, popsIn: Bool = false) {
        self.init(.art(art), width, sparkles, popsIn)
    }

    private init(_ picture: Picture, _ width: CGFloat, _ sparkles: Bool, _ popsIn: Bool) {
        self.picture = picture
        self.width = width
        self.sparkles = sparkles
        self.popsIn = popsIn
    }

    var body: some View {
        Group {
            // The id makes a new picture pop in again.
            if popsIn { drawing.popIn().id(picture) } else { drawing }
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder private var drawing: some View {
        switch picture {
        case .art(let art): Image(art.asset(sparkles: sparkles)).resizable().scaledToFit().frame(width: width)
        case .emoji(let emoji): Text(emoji).font(.system(size: width * 0.7)).fixedSize().frame(width: width, height: width)
        }
    }
}
