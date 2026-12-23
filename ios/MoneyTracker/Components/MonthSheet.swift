import SwiftUI

/// The month as a button that opens the month sheet.
struct MonthPill: View {
    let month: String
    /// nil in a toolbar, which draws its own glass.
    var fill: PillFill? = .sunken
    let onPick: (String) -> Void
    @State private var isPicking = false
    @State private var picks = 0
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        Group {
            if let fill { button.buttonStyle(.pill(fill)) } else { button }
        }
        // Without this, rounding makes the pill choose the short month although the long one fits.
        .fixedSize(horizontal: !textSize.isAccessibilitySize, vertical: false)
        .minimumScaleFactor(0.5)
        .accessibilityLabel("Month: \(Labels.month(month))")
        .sheet(isPresented: $isPicking) {
            MonthSheet(selected: month) {
                guard let picked = $0 else { return }
                if picked != month { picks += 1 }
                onPick(picked)
            }
        }
        .sensoryFeedback(.selection, trigger: picks)
    }

    private var button: some View {
        Button { isPicking = true } label: {
            HStack(spacing: Spacing.small) {
                ViewThatFits(in: .horizontal) {
                    Text(Labels.month(month))
                    Text("\(Labels.shortMonthName(month)) \(month.prefix(4))")
                }
                .lineLimit(1)
                Image(systemName: "chevron.down").imageScale(.small)
            }
        }
    }
}

/// Picks a month, then closes. Show it with `.sheet`. nil is all time.
struct MonthSheet: View {
    let selected: String?
    var allowsAll = false
    var title = "Month"
    let onPick: (String?) -> Void

    @State private var totals: [String: Int] = [:]
    @State private var hasFailed = false
    @State private var shownYear: Int?
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var textSize

    private var year: Int { shownYear ?? Self.year(selected ?? app.currentMonth) }
    private var firstYear: Int { min(year, ([app.currentMonth] + totals.keys).map(Self.year).min()!) }

    var body: some View {
        SheetPage(title, height: allowsAll ? 520 : 440) {
            if allowsAll {
                OptionRow("All time", detail: "Every month", isSelected: selected == nil) { pick(nil) }
                    .background(.sunken, in: .rect(cornerRadius: Radius.input))
            }
            HStack {
                yearButton("Previous year", icon: "chevron.left", to: year - 1, isEnabled: year > firstYear)
                Text(String(year))
                    .textStyle(.heading)
                    .foregroundStyle(.ink)
                    .rolls(to: Double(year))
                    .frame(maxWidth: .infinity)
                yearButton("Next year", icon: "chevron.right", to: year + 1, isEnabled: year < Self.year(app.currentMonth))
            }
            LazyVGrid(columns: Array(repeating: GridItem(spacing: Spacing.small), count: textSize.isAccessibilitySize ? 2 : 3), spacing: Spacing.small) {
                ForEach(1...12, id: \.self) { monthButton(String(format: "%04d-%02d", year, $0)) }
            }
            if hasFailed {
                AdaptiveStack(spacing: Spacing.small, stackedSpacing: 0) {
                    Text("Couldn’t load the totals.").textStyle(.detail).foregroundStyle(.muted)
                    Button("Try again") { app.refresh() }.buttonStyle(.text())
                }
                .frame(maxWidth: .infinity)
            }
        }
        .task(id: app.version) {
            do {
                let months = try await app.request { try await $0.months() }
                totals = Dictionary(months.map { ($0.month, $0.total) }) { $1 }
                hasFailed = false
            } catch {
                hasFailed = !(error is CancellationError)
            }
        }
    }

    private func pick(_ month: String?) {
        dismiss()
        onPick(month)
    }

    private func yearButton(_ label: String, icon: String, to newYear: Int, isEnabled: Bool) -> some View {
        Button { shownYear = newYear } label: {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.ink)
                .frame(width: 44, height: 44)
                .background(.sunken, in: .circle)
        }
        .buttonStyle(.press)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.4)
        .accessibilityLabel(label)
        .accessibilityValue(String(year))
    }

    private func monthButton(_ month: String) -> some View {
        let isSelected = month == selected, isNow = month == app.currentMonth, isFuture = month > app.currentMonth
        return Button { pick(month) } label: {
            VStack(spacing: 0) {
                HStack(spacing: 6) {
                    Text(Labels.shortMonthName(month)).textStyle(.body).fontWeight(.semibold)
                    if isNow { Circle().fill(isSelected ? .onAccent : .good).frame(width: 6, height: 6) }
                }
                if !isFuture {
                    Text(totals[month].map(Money.short) ?? "—")
                        .textStyle(.detail)
                        .foregroundStyle(isSelected ? .onAccent : .muted)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .padding(.horizontal, Spacing.tight)
            .padding(.vertical, Spacing.small)
            .frame(maxWidth: .infinity, minHeight: 64)
            .foregroundStyle(isSelected ? .onAccent : isFuture ? .muted : .ink)
            .background(isSelected ? .accent : isFuture ? .clear : .sunken, in: .rect(cornerRadius: Radius.input))
            .contentShape(.rect)
        }
        .buttonStyle(.press)
        .disabled(isFuture)
        .opacity(isFuture ? 0.6 : 1)
        .accessibilityLabel([Labels.month(month), totals[month].map(Money.signed), isNow ? "current month" : nil].compactMap(\.self).joined(separator: ", "))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private static func year(_ month: String) -> Int { Int(month.prefix(4)) ?? 0 }
}
