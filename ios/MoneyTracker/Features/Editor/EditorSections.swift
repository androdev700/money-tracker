import SwiftUI

struct EditorSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            Text(title)
                .textStyle(.detail)
                .fontWeight(.semibold)
                .foregroundStyle(.ink2)
                .accessibilityAddTraits(.isHeader)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct EditorHint: View {
    let text: String

    var body: some View {
        Text(text).textStyle(.detail).foregroundStyle(.muted).padding(.horizontal, Spacing.tight)
    }
}

struct KindPicker: View {
    let kinds: [Txn.Kind]
    @Binding var kind: Txn.Kind
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            // The segmented control's words don't grow with the text size.
            if textSize.isAccessibilitySize {
                FlowLayout {
                    ForEach(kinds, id: \.self) { option in
                        Button(option.editorName) { kind = option }
                            .buttonStyle(.pill(kind == option ? .accent : .sunken))
                            .accessibilityAddTraits(kind == option ? .isSelected : [])
                    }
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel("Type")
            } else {
                Picker("Type", selection: $kind) {
                    ForEach(kinds, id: \.self) { Text($0.editorName) }
                }
                .pickerStyle(.segmented)
                .controlSize(.extraLarge)
            }
            if kind == .excluded {
                EditorHint(text: "Not counted: card bill payments, transfers to your own accounts, wallet top-ups.")
            }
        }
        .sensoryFeedback(.selection, trigger: kind)
    }
}

private extension Txn.Kind {
    var editorName: String { self == .excluded ? "Not spend" : rawValue.capitalisedFirst }
}

/// Shops you have been to before, as chips under the field.
struct MerchantSuggestions: View {
    let suggestions: [MerchantSuggestion]
    let onPick: (MerchantSuggestion) -> Void
    @Environment(AppModel.self) private var app
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        FlowLayout {
            ForEach(suggestions) { suggestion in
                let category = app.category(suggestion.categoryId)
                Button { onPick(suggestion) } label: {
                    HStack(spacing: Spacing.small) {
                        Tile(icon: category?.icon, color: category?.color, size: .small, isRound: true)
                        Text(suggestion.merchant).textStyle(.detail).fontWeight(.semibold).multilineTextAlignment(.leading)
                            .lineLimit(textSize.isAccessibilitySize ? 2 : 1)
                    }
                    .padding(.leading, 6)
                    .padding(.trailing, Spacing.page)
                    .frame(minHeight: 44)
                    .background(.sunken, in: .rect(cornerRadius: 22))
                    .contentShape(.rect(cornerRadius: 22))
                }
                .buttonStyle(.press)
            }
        }
    }
}

struct WhenPicker: View {
    @Binding var when: String
    let today: String

    var body: some View {
        let day = String(when.prefix(10))
        VStack(alignment: .leading, spacing: Spacing.small) {
            FlowLayout {
                ForEach([("Today", today), ("Yesterday", IST.shiftDay(today, by: -1))], id: \.0) { name, date in
                    Button(name) { when = IST.move(when, to: date) }
                        .buttonStyle(.pill(day == date ? .accent : .sunken))
                        .accessibilityAddTraits(day == date ? .isSelected : [])
                }
            }
            // Two pickers, so they wrap at the largest text sizes.
            FlowLayout {
                DatePicker("Date", selection: date, displayedComponents: .date)
                DatePicker("Time", selection: date, displayedComponents: .hourAndMinute)
            }
            .labelsHidden()
            .datePickerStyle(.compact)
            // They don't wrap: any larger and the date is cut off on a narrow phone.
            .dynamicTypeSize(...DynamicTypeSize.accessibility3)
            .environment(\.calendar, IST.calendar)
            .environment(\.timeZone, IST.timeZone)
            .environment(\.locale, Self.locale)
        }
        .sensoryFeedback(.selection, trigger: day)
    }

    /// "9:05 pm", as everywhere in the app, also on a phone set to 24 hours.
    private static let locale = {
        var parts = Locale.Components(locale: IST.locale)
        parts.hourCycle = .oneToTwelve
        return Locale(components: parts)
    }()

    private var date: Binding<Date> {
        Binding { IST.date(when) ?? .now } set: { when = IST.serverDate($0) }
    }
}
