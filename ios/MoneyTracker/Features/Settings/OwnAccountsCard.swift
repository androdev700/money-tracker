import SwiftUI

nonisolated enum OwnAccounts {
    enum Refusal: LocalizedError, Equatable {
        case tooLong, tooMany, alreadyThere

        var errorDescription: String? {
            switch self {
            case .tooLong: "That’s too long for an account. Use its last 4 digits or a UPI ID."
            case .tooMany: "You can have up to 50 accounts."
            case .alreadyThere: "That’s already on the list."
            }
        }
    }

    /// Several can be pasted at once, on separate lines or with commas between them.
    static func adding(_ typed: String, to accounts: [String]) throws(Refusal) -> [String] {
        let new = typed.split { $0.isNewline || $0 == "," }.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        guard new.allSatisfy({ $0.utf16.count <= 80 }) else { throw .tooLong }
        let all = new.reduce(into: accounts) { all, account in if !all.contains(account) { all.append(account) } }
        guard all.count > accounts.count else { throw .alreadyThere }
        guard all.count <= 50 else { throw .tooMany }
        return all
    }

    static func removing(_ account: String, from accounts: [String]) -> [String] {
        var left = accounts
        if let index = left.firstIndex(of: account) { left.remove(at: index) }
        return left
    }
}

struct OwnAccountsCard: View {
    @Binding var accounts: [String]?
    let loadFailed: Bool
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var typed = ""
    @State private var problem: String?
    @State private var isSaving = false
    @State private var outcomes = SaveOutcomes()

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.medium) {
            SectionHeading(
                "Your own accounts",
                hint: "Money sent to these isn’t counted as spend. Add the last 4 digits of another account, or your UPI ID. Then re-read emails."
            )
            if let accounts {
                VStack(spacing: 0) {
                    // The server allows the same account twice.
                    ForEach(Array(accounts.enumerated()), id: \.offset) { index, account in
                        AdaptiveStack(stackedSpacing: 0) {
                            Text(account).textStyle(.body).fontWeight(.semibold).frame(maxWidth: .infinity, alignment: .leading)
                            Button("Remove") { save { OwnAccounts.removing(account, from: $0) } }
                                .buttonStyle(.text(.danger))
                                .accessibilityLabel("Remove \(account)")
                        }
                        .padding(.vertical, Spacing.tight)
                        .rowLine(index > 0)
                    }
                }
                AddField("9911 or you@bank", label: "Account to add", text: $typed, isSaving: isSaving, add: add)
                if let problem { ProblemText(problem) }
            } else {
                CardPlaceholder(loadFailed: loadFailed)
            }
        }
        .disabled(isSaving)
        .card()
        .feedback(for: outcomes)
        .onChange(of: typed) { problem = nil }
    }

    private func add() {
        do {
            _ = try OwnAccounts.adding(typed, to: accounts ?? [])
        } catch {
            problem = error.localizedDescription
            outcomes.add(false)
            return
        }
        let new = typed
        save { (try? OwnAccounts.adding(new, to: $0)) ?? $0 } then: { typed = "" }
    }

    /// The server only takes the whole list, so the change is made to its latest one: another device may have changed it.
    private func save(_ change: @escaping ([String]) -> [String], then done: @escaping () -> Void = {}) {
        guard !isSaving else { return }
        isSaving = true
        Task {
            var saved: [String]?
            let isSaved = await app.spends.perform { saved = try await $0.setOwnAccounts(change(try await $0.ownAccounts())) }
            if isSaved {
                withAnimation(reduceMotion ? nil : .smooth) { accounts = saved }
                done()
            }
            outcomes.add(isSaved)
            isSaving = false
        }
    }
}

/// A field on a card with an Add button, and what else belongs on its left.
struct AddField<Leading: View>: View {
    private let example: String
    private let label: String
    @Binding private var text: String
    private let isSaving: Bool
    private let add: () -> Void
    private let leading: Leading
    @Environment(\.dynamicTypeSize) private var textSize

    init(
        _ example: String, label: String, text: Binding<String>, isSaving: Bool, add: @escaping () -> Void,
        @ViewBuilder leading: () -> Leading = { EmptyView() }
    ) {
        self.example = example
        self.label = label
        _text = text
        self.isSaving = isSaving
        self.add = add
        self.leading = leading()
    }

    private var isEmpty: Bool { text.allSatisfy(\.isWhitespace) }

    var body: some View {
        AdaptiveStack(spacing: Spacing.small) {
            HStack(spacing: Spacing.small) {
                leading
                TextField(label, text: $text, prompt: Text(verbatim: example).foregroundStyle(.muted))
                    .textStyle(.body)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .onSubmit { if !isEmpty { add() } }
                    .padding(.horizontal, Spacing.small)
                    .frame(minHeight: 44)
                    // With a prompt, the title isn't read out.
                    .accessibilityLabel(label)
            }
            Button(action: add) {
                Text("Add")
                    .spinner(isSaving)
                    .controlSize(.small)
            }
            .buttonStyle(.pill(fillsWidth: textSize.isAccessibilitySize))
            .disabled(isEmpty)
        }
        .padding(Spacing.small)
        .background(.bg, in: .rect(cornerRadius: Radius.smallCard))
    }
}

/// Why something typed wasn't accepted.
struct ProblemText: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .textStyle(.detail)
            .foregroundStyle(.danger)
            .onAppear { announce(text) }
    }
}
