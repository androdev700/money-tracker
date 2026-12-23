import SwiftUI

/// Views side by side, or under each other at the accessibility text sizes.
struct AdaptiveStack<Content: View>: View {
    var spacing = Spacing.medium
    var stackedSpacing = Spacing.small
    @ViewBuilder let content: Content
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        let layout = textSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: stackedSpacing)) : AnyLayout(HStackLayout(spacing: spacing))
        layout { content }
    }
}

/// Views next to each other that wrap onto new lines, like words.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    var lineSpacing: CGFloat = 8
    /// Set it to make every line fill the width, with each view at least this share of it.
    var minimumShare: CGFloat?

    private struct Line {
        var views: [(view: LayoutSubview, size: CGSize)] = []
        var width: CGFloat = 0
        var height: CGFloat { views.map(\.size.height).max() ?? 0 }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let available = proposal.width ?? .infinity
        let lines = lines(subviews, in: available)
        let height = lines.reduce(0) { $0 + $1.height } + lineSpacing * CGFloat(max(0, lines.count - 1))
        let isFilled = minimumShare != nil && available.isFinite
        return CGSize(width: isFilled ? available : lines.map(\.width).max() ?? 0, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for line in lines(subviews, in: bounds.width) {
            let extra = minimumShare == nil ? 0 : (bounds.width - line.width) / CGFloat(line.views.count)
            var x = bounds.minX
            for (view, size) in line.views {
                view.place(at: CGPoint(x: x, y: y + line.height / 2), anchor: .leading, proposal: ProposedViewSize(width: size.width + extra, height: size.height))
                x += size.width + extra + spacing
            }
            y += line.height + lineSpacing
        }
    }

    private func lines(_ subviews: Subviews, in width: CGFloat) -> [Line] {
        let minimum = width.isFinite ? width * (minimumShare ?? 0) : 0
        return subviews.reduce(into: []) { lines, view in
            var size = view.sizeThatFits(.unspecified)
            if size.width > width { size = CGSize(width: width, height: view.sizeThatFits(ProposedViewSize(width: width, height: nil)).height) }
            size.width = max(size.width, minimum)
            // The width was often measured from these same views, so rounding must not make the last one wrap.
            if let last = lines.last, last.width + spacing + size.width <= width + 0.5 {
                lines[lines.count - 1].views.append((view, size))
                lines[lines.count - 1].width += spacing + size.width
            } else {
                lines.append(Line(views: [(view, size)], width: size.width))
            }
        }
    }
}
