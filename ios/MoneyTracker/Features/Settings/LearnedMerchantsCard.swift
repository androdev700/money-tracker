import SwiftUI

struct LearnedMerchantsCard: View {
    let rules: [Rule]?
    let loadFailed: Bool
    @State private var outcomes = SaveOutcomes()

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.medium) {
            SectionHeading("Learned merchants", hint: "Created when you pick a category. Remove one to let auto-categorising decide again.")
            if let rules {
                if rules.isEmpty { Text("None yet.").textStyle(.detail).foregroundStyle(.muted) }
                LazyVStack(spacing: 0) {
                    ForEach(rules) { rule in
                        RuleRow(rule: rule) { outcomes.add($0) }.rowLine(rule.id != rules.first?.id)
                    }
                }
            } else {
                CardPlaceholder(loadFailed: loadFailed)
            }
        }
        .card()
        .feedback(for: outcomes)
    }
}

private struct RuleRow: View {
    let rule: Rule
    let onSaved: (Bool) -> Void
    @Environment(AppModel.self) private var app
    @State private var isSaving = false

    private var name: String { rule.displayName ?? rule.merchantKey }

    var body: some View {
        // The shared one, so that this row always agrees with the category's own row.
        let category = app.category(rule.categoryId)
        AdaptiveStack(stackedSpacing: 0) {
            HStack(spacing: Spacing.medium) {
                Tile(icon: category?.icon ?? rule.categoryIcon, color: category?.color)
                VStack(alignment: .leading, spacing: 2) {
                    Text(name).textStyle(.body).fontWeight(.semibold)
                    Text("\(category?.title ?? rule.categoryName.capitalisedFirst) · \(rule.txnCount)×").textStyle(.detail).foregroundStyle(.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
            Button("Remove", action: remove)
                .buttonStyle(.text(.danger))
                .accessibilityLabel("Remove rule for \(name)")
                .disabled(isSaving)
        }
        .padding(.vertical, 10)
    }

    private func remove() {
        guard !isSaving else { return }
        isSaving = true
        Task {
            onSaved(await app.spends.perform { try await $0.forgetRule(rule.merchantKey) })
            isSaving = false
        }
    }
}
