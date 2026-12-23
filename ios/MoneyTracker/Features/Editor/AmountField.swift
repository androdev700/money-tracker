import SwiftUI

/// A big ₹ amount, grouped while it is typed and set smaller when it doesn't fit.
struct AmountField: View {
    @Binding var text: String
    let onSubmit: () -> Void
    @State private var width: CGFloat = 0
    @ScaledMetric(relativeTo: .largeTitle) private var fullSize = 48

    var body: some View {
        let font = font
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text("₹").font(Font(font.withSize(font.pointSize * 0.7))).accessibilityHidden(true)
            AmountTextField(text: $text, font: font, onSubmit: onSubmit)
        }
        // As high as the full size, so the page stays put when the amount gets smaller.
        .frame(maxWidth: .infinity, minHeight: max(72, fullFont.lineHeight))
        .onGeometryChange(for: CGFloat.self, of: \.size.width) { width = $0 }
    }

    private var fullFont: UIFont { .monospacedDigitSystemFont(ofSize: fullSize, weight: .heavy) }

    private var font: UIFont {
        let needed = AmountTextField.width(of: "₹" + text, in: fullFont) + 4
        return width > 0 && needed > width ? fullFont.withSize(fullSize * width / needed) : fullFont
    }
}

/// SwiftUI's own field moves the cursor to the end when its text is regrouped.
private struct AmountTextField: UIViewRepresentable {
    @Binding var text: String
    let font: UIFont
    let onSubmit: () -> Void

    static func width(of text: String, in font: UIFont) -> CGFloat {
        // The cursor needs a little room of its own.
        ceil((text as NSString).size(withAttributes: [.font: font]).width) + 6
    }

    func makeUIView(context: Context) -> UITextField {
        let field = UITextField()
        field.delegate = context.coordinator
        field.keyboardType = .decimalPad
        field.textColor = .ink
        field.attributedPlaceholder = NSAttributedString(string: "0", attributes: [.foregroundColor: UIColor.ink.withAlphaComponent(0.35)])
        field.accessibilityLabel = "Amount"
        field.setContentHuggingPriority(.required, for: .vertical)
        return field
    }

    func updateUIView(_ field: UITextField, context: Context) {
        context.coordinator.parent = self
        if field.font != font { field.font = font }
        if field.text != text { field.text = text }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextField, context: Context) -> CGSize? {
        let width = Self.width(of: text.isEmpty ? "0" : text, in: font)
        return CGSize(width: min(width, proposal.width ?? width), height: ceil(font.lineHeight))
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: AmountTextField

        init(_ parent: AmountTextField) { self.parent = parent }

        func textField(_ field: UITextField, shouldChangeCharactersIn range: NSRange, replacementString string: String) -> Bool {
            let edit = AmountEdit(field.text ?? "", replacing: range.location..<(range.location + range.length), with: string)
            field.text = edit.text
            if let cursor = field.position(from: field.beginningOfDocument, offset: edit.cursor) {
                field.selectedTextRange = field.textRange(from: cursor, to: cursor)
            }
            parent.text = edit.text
            return false
        }

        func textFieldShouldReturn(_ field: UITextField) -> Bool {
            parent.onSubmit()
            return false
        }
    }
}

/// One change to a grouped amount, and where the cursor goes after it.
struct AmountEdit: Equatable {
    var text: String
    var cursor: Int

    /// `range` counts characters. An amount has only digits, commas and a point.
    init(_ old: String, replacing range: Range<Int>, with typed: String) {
        let characters = Array(old)
        var range = range.clamped(to: 0..<characters.count)
        // Deleting a comma deletes the digit before it, or the comma would come straight back.
        if typed.isEmpty, range.count == 1, characters[range.lowerBound] == ",", range.lowerBound > 0 {
            range = range.lowerBound - 1..<range.upperBound
        }
        // The number pad has "," for "." in some regions, and other digits in some languages.
        let typed = typed == "," ? "." : String(typed.map { $0.isNumber ? $0.wholeNumberValue.map(String.init)?.first ?? $0 : $0 })
        let head = String(characters[..<range.lowerBound]) + typed, tail = String(characters[range.upperBound...])

        if typed.count == 1, !Self.hasRoom(for: head + tail) {
            self.init(text: old, cursor: range.lowerBound)
            return
        }
        let text = AmountInput.format(head + tail)
        // What was behind the cursor stays behind it, whatever happens to the commas and zeros before it.
        var left = tail.filter { $0 != "," }.count
        var cursor = text.count
        for character in text.reversed() where left > 0 {
            cursor -= 1
            if character != "," { left -= 1 }
        }
        self.init(text: text, cursor: cursor)
    }

    private init(text: String, cursor: Int) {
        self.text = text
        self.cursor = cursor
    }

    /// A digit too many would push out the last one, which is confusing while typing in the middle.
    private static func hasRoom(for text: String) -> Bool {
        let parts = text.filter { $0 != "," }.split(separator: ".", omittingEmptySubsequences: false)
        return parts.count <= 2 && parts[0].count <= 9 && (parts.count < 2 || parts[1].count <= 2)
    }
}
