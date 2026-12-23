import SwiftUI

/// Daily spend so far this month, as decoration beside a figure. Draws itself in from the 1st, again whenever it changes.
struct Sparkline: View {
    /// From 0 to 1, at least two of them.
    let heights: [Double]

    var body: some View {
        Drawing(heights: heights)
            .id(heights)
            // Room for the dot and the line's thickness.
            .padding(.vertical, 4)
            .padding(.trailing, 2)
            .frame(height: 52)
            .accessibilityHidden(true)
    }

    private struct Drawing: View {
        let heights: [Double]
        @State private var isDrawn = false
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            ZStack {
                Trace(heights: heights, isClosed: true).fill(.chartBar.opacity(0.15)).opacity(isDrawn ? 1 : 0)
                Trace(heights: heights)
                    .trim(from: 0, to: isDrawn || reduceMotion ? 1 : 0)
                    .stroke(.chartBarStrong, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    .opacity(isDrawn || !reduceMotion ? 1 : 0)
                GeometryReader { geometry in
                    Circle()
                        .fill(.chartBarStrong)
                        .frame(width: 10, height: 10)
                        .scaleEffect(isDrawn || reduceMotion ? 1 : 0)
                        .opacity(isDrawn ? 1 : 0)
                        .position(x: geometry.size.width, y: geometry.size.height * (1 - (heights.last ?? 0)))
                        .animation(reduceMotion ? nil : .pop.delay(0.55), value: isDrawn)
                }
            }
            .onAppear { withAnimation(.easeOut(duration: reduceMotion ? 0.2 : 0.7)) { isDrawn = true } }
        }
    }
}

private nonisolated struct Trace: Shape {
    let heights: [Double]
    /// Down to the baseline, to fill it.
    var isClosed = false

    func path(in rect: CGRect) -> Path {
        let step = rect.width / Double(max(1, heights.count - 1))
        let points = heights.enumerated().map { CGPoint(x: rect.minX + Double($0.offset) * step, y: rect.maxY - $0.element * rect.height) }
        return Path { path in
            path.addLines(isClosed ? [CGPoint(x: rect.minX, y: rect.maxY)] + points + [CGPoint(x: rect.maxX, y: rect.maxY)] : points)
        }
    }
}
