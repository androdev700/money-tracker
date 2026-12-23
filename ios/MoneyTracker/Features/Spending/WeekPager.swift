import SwiftUI
import UIKit

/// The month's weeks side by side. Swipe to change week, tap to pick a day, or hold and slide across the days.
struct WeekPager: View {
    let month: SpendingMonth
    let day: String
    /// May get the day that is already selected.
    let onPick: (String) -> Void

    private nonisolated struct Page: Equatable, Sendable {
        var width: CGFloat = 0
        var index = 0
    }

    @State private var position = ScrollPosition(idType: SpendingMonth.Week.ID.self)
    @State private var phase = ScrollPhase.idle
    @State private var page = Page()
    /// The chart is on its way to the selected day's week, so weeks it passes aren't picked.
    @State private var isFollowing = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var index: Int { month.weekIndex(of: day) }
    private var isDragged: Bool { phase == .interacting || phase == .decelerating }

    private var openingAnchor: UnitPoint { UnitPoint(x: Double(index) / Double(max(1, month.weeks.count - 1)), y: 0) }

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 0) {
                ForEach(month.weeks) { week in
                    WeekColumns(week: week, day: day, onPick: onPick)
                        .padding(.horizontal, WeekColumns.inset)
                        .containerRelativeFrame(.horizontal)
                        .accessibilityHidden(week.id != month.weeks[index].id)
                }
            }
            .scrollTargetLayout()
        }
        // The new month arrives with a fade, which would also slide the weeks to their new places.
        .transaction(value: month.month) { if reduceMotion { $0.animation = nil } }
        .scrollTargetBehavior(.paging)
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        .scrollPosition($position)
        .defaultScrollAnchor(openingAnchor, for: .initialOffset)
        .defaultScrollAnchor(.trailing, for: .sizeChanges)
        .background { selection }
        .onTapGesture { pick(at: $0.x) }
        .gesture(HoldGesture { pick(at: $0.x) })
        .onScrollPhaseChange { old, new in
            phase = new
            if isDragged { isFollowing = false }
            guard new == .idle, old != .idle else { return }
            // VoiceOver scrolls without a drag.
            if !isFollowing { pickWeek(page.index) }
            isFollowing = false
        }
        .onScrollGeometryChange(for: Page.self) { geometry in
            let width = geometry.containerSize.width
            return Page(width: width, index: width > 0 ? Int((geometry.contentOffset.x / width).rounded()) : 0)
        } action: { _, new in
            page = new
            if isDragged { pickWeek(new.index) }
        }
        .onChange(of: index) {
            if !isDragged { follow(animated: true) }
        }
        .onChange(of: month.month) { follow(animated: false) }
    }

    /// Stays in place while the weeks move over it.
    private var selection: some View {
        GeometryReader { geometry in
            if let slot = month.weeks[index].slot(of: day) {
                let column = (geometry.size.width - 2 * WeekColumns.inset) / 7
                let capsule = Capsule()
                    .fill(.chartBarGlow)
                    .frame(width: min(WeekColumns.maxWidth, column))
                    .frame(width: column)
                    .offset(x: WeekColumns.inset + column * CGFloat(slot))
                ZStack(alignment: .leading) {
                    if reduceMotion { capsule.id(slot).transition(.opacity) } else { capsule }
                }
                .animation(.spring(duration: 0.45, bounce: 0.25).orFade(reduceMotion), value: slot)
            }
        }
    }

    private func follow(animated: Bool) {
        guard page.index != index || !animated else { return }
        isFollowing = animated && !reduceMotion
        withAnimation(isFollowing ? .smooth(duration: 0.4) : nil) { position.scrollTo(id: month.weeks[index].id) }
    }

    private func pickWeek(_ index: Int) {
        if index != self.index, let target = month.day(inWeek: index, from: day) { onPick(target) }
    }

    private func pick(at x: CGFloat) {
        let column = (page.width - 2 * WeekColumns.inset) / 7
        guard column > 0 else { return }
        let slot = min(6, max(0, Int((x - WeekColumns.inset) / column)))
        let bar = month.weeks[index].bars[slot]
        if bar.day.isSelectable { onPick(bar.id) }
    }
}

private struct WeekColumns: View {
    static let inset = Spacing.medium
    static let maxWidth: CGFloat = 44

    let week: SpendingMonth.Week
    let day: String
    let onPick: (String) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(week.bars.indices, id: \.self) { slot in
                let bar = week.bars[slot]
                let isSelected = bar.id == day
                DayColumn(bar: bar, isSelected: isSelected)
                    .equatable()
                    .accessibilityRepresentation {
                        Button(bar.label) { onPick(bar.id) }
                            .disabled(!bar.day.isSelectable)
                            .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
            }
        }
        // Seven columns share the width, so the text can only grow this far. The day is written out above the chart.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}

private struct DayColumn: View, Equatable {
    let bar: SpendingMonth.Bar
    let isSelected: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .subheadline) private var circle = 28

    nonisolated static func == (a: Self, b: Self) -> Bool { a.bar == b.bar && a.isSelected == b.isSelected }

    var body: some View {
        VStack(spacing: 0) {
            Color.clear
                .frame(height: Bars.track)
                .overlay(alignment: .bottom) { if bar.day.isSelectable { capsule } }
            Text(Labels.weekdayLetter(bar.day.date))
                .font(.caption)
                .foregroundStyle(.onTint)
                .opacity(bar.day.isSelectable ? 1 : 0.45)
                .padding(.top, Spacing.small)
            Text(String(bar.day.number))
                .textStyle(.detail)
                .fontWeight(.semibold)
                .foregroundStyle(isSelected ? .bg : .onTint)
                .opacity(bar.day.isSelectable ? 1 : 0.45)
                .frame(width: circle, height: circle)
                .background { Circle().fill(.ink).opacity(isSelected ? 1 : 0).scaleEffect(isSelected || reduceMotion ? 1 : 0.6) }
                .padding(.top, 2)
        }
        .padding(.top, 10)
        .padding(.bottom, Spacing.small)
        .frame(maxWidth: WeekColumns.maxWidth)
        .frame(maxWidth: .infinity)
        .animation(.fade, value: isSelected)
        // The day may change together with the week, and then the fade would slide its circle across.
        .geometryGroup()
    }

    private var capsule: some View {
        Capsule()
            .fill(fill)
            .overlay(alignment: .top) {
                if bar.isOffScale {
                    Rectangle()
                        .fill(isSelected ? .chartBarGlow : .pastelSky)
                        .frame(height: 6)
                        .padding(.horizontal, -4)
                        .rotationEffect(.degrees(-20))
                        .padding(.top, 28)
                }
            }
            .clipShape(.capsule)
            .containerRelativeFrame(.horizontal) { width, _ in min(WeekColumns.maxWidth, (width - 2 * WeekColumns.inset) / 7) * 0.62 }
            .frame(height: bar.height)
            .animation(reduceMotion ? nil : .spring(duration: 0.5, bounce: 0.2), value: bar.height)
    }

    private var fill: Color {
        if bar.total < 0 { return .good }
        if bar.total == 0 { return isSelected ? .pastelSky : .chartBarGlow }
        return isSelected ? .chartBarStrong : .chartBar
    }
}

/// Follows a finger that was held still first. UIKit's recogniser, because SwiftUI's would stop swipes from scrolling the chart and the page.
private struct HoldGesture: UIGestureRecognizerRepresentable {
    let onMove: (CGPoint) -> Void

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let recognizer = UILongPressGestureRecognizer()
        recognizer.minimumPressDuration = 0.2
        return recognizer
    }

    func handleUIGestureRecognizerAction(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        if recognizer.state == .began || recognizer.state == .changed { onMove(context.converter.localLocation) }
    }
}
