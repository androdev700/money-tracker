import SwiftUI

nonisolated enum CategoryName {
    static let limit = 30

    /// What to save after `typed` was entered in the field, or nil when there is nothing to change.
    static func change(from name: String, typed: String) -> String? {
        let new = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        return new.isEmpty || new.lowercased() == name ? nil : new
    }

    static func isTooLong(_ name: String) -> Bool { name.unicodeScalars.count > limit }
    static let tooLong = "A name can have up to \(limit) characters"
}

struct CategoriesCard: View {
    let loadFailed: Bool
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var outcomes = SaveOutcomes()

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.medium) {
            SectionHeading("Categories", hint: "Tap an icon, a name or a colour to change it. Hidden ones keep their spends.")
            if app.categories.isEmpty {
                CardPlaceholder(loadFailed: loadFailed)
            } else {
                VStack(spacing: 0) {
                    ForEach(app.categories) { category in
                        CategoryRow(category: category) { outcomes.add($0) }.rowLine(category.id != app.categories.first?.id)
                    }
                }
                .animation(reduceMotion ? nil : .smooth, value: app.categories)
                NewCategory { outcomes.add($0) }
            }
        }
        .card()
        .feedback(for: outcomes)
    }
}

private struct CategoryRow: View {
    enum Choice: Identifiable {
        case icon, colour
        var id: Self { self }
    }

    let category: Category
    let onSaved: (Bool) -> Void
    @Environment(AppModel.self) private var app
    @State private var name: String
    @State private var choice: Choice?
    @State private var isSaving = false
    /// The name being saved.
    @State private var newName: String?
    @FocusState private var isTyping: Bool

    init(category: Category, onSaved: @escaping (Bool) -> Void) {
        self.category = category
        self.onSaved = onSaved
        _name = State(initialValue: category.title)
    }

    var body: some View {
        AdaptiveStack(spacing: Spacing.tight, stackedSpacing: 0) {
            HStack(spacing: Spacing.tight) {
                Button { open(.icon) } label: { Tile(icon: category.icon, color: category.color) }
                    .buttonStyle(.press)
                    .opacity(category.archived ? 0.4 : 1)
                    .accessibilityLabel("Change \(category.name) icon")
                    .disabled(isSaving)
                nameField
            }
            HStack(spacing: Spacing.tight) {
                if !category.archived {
                    Button { open(.colour) } label: {
                        Circle()
                            .fill(Color(hex: category.color) ?? .muted)
                            .frame(width: 24, height: 24)
                            .frame(width: 44, height: 44)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.press)
                    .accessibilityLabel("Change \(category.name) colour")
                }
                Button(category.archived ? "Restore" : "Hide", action: hideOrRestore)
                    .buttonStyle(.text(category.archived ? .good : .ink2))
                    .accessibilityLabel("\(category.archived ? "Restore" : "Hide") \(category.name)")
            }
            .fixedSize()
            .disabled(isSaving)
        }
        .padding(.vertical, Spacing.small)
        .sheet(item: $choice) { choice in
            switch choice {
            case .icon:
                IconSheet(selected: category.icon, color: category.color) { icon in
                    if icon != category.icon { save { _ = try await $0.updateCategory(category.id, icon: icon) } }
                }
            case .colour:
                ColourSheet(category: category, onPick: recolour)
            }
        }
    }

    private var nameField: some View {
        // Vertical so that a long name wraps instead of being cut off.
        TextField("\(category.name) name", text: $name, axis: .vertical)
            .textStyle(.body)
            .fontWeight(.semibold)
            .foregroundStyle(category.archived ? .muted : .ink)
            .autocorrectionDisabled()
            .submitLabel(.done)
            .focused($isTyping)
            .padding(.horizontal, Spacing.small)
            .frame(minHeight: 44)
            .background(isTyping ? .bg : .clear, in: .rect(cornerRadius: Radius.input))
            .contentShape(.rect)
            .onTapGesture { isTyping = true }
            .accessibilityLabel("\(category.name) name")
            .onChange(of: name) {
                guard name.contains(where: \.isNewline) else { return }
                name.removeAll(where: \.isNewline)
                isTyping = false
            }
            .onChange(of: isTyping) { if !isTyping { rename() } }
            // Leaving in the middle of typing doesn't change the focus. After a change of server the categories are gone, and this name isn't for the new one.
            .onDisappear { if app.category(category.id) != nil { rename() } }
            .onChange(of: category.name) { if !isTyping { name = category.title } }
    }

    private func open(_ choice: Choice) {
        isTyping = false
        self.choice = choice
    }

    private func rename() {
        guard let new = CategoryName.change(from: category.name, typed: name) else {
            name = category.title
            return
        }
        guard new != newName else { return }
        guard !CategoryName.isTooLong(new) else {
            app.showToast(CategoryName.tooLong, tone: .failure)
            onSaved(false)
            name = category.title
            return
        }
        newName = new
        Task {
            let isSaved = await app.spends.perform { _ = try await $0.updateCategory(category.id, name: new) }
            newName = nil
            onSaved(isSaved)
            if !isSaved, !isTyping { name = category.title }
        }
    }

    private func hideOrRestore() {
        isTyping = false
        save { _ = try await $0.updateCategory(category.id, archived: !category.archived) }
    }

    /// The seeded colours aren't in the palette, so Undo is the only way back to one.
    private func recolour(_ hex: String) {
        let id = category.id, old = category.color
        save("\(category.title) recoloured", undo: .init(label: "Undo") { [app] in
            await app.spends.performUndo { _ = try await $0.updateCategory(id, color: old) }
        }) {
            _ = try await $0.updateCategory(id, color: hex)
        }
    }

    private func save(_ toast: String? = nil, undo: Toast.Action? = nil, _ call: @escaping (APIClient) async throws -> Void) {
        guard !isSaving else { return }
        isSaving = true
        Task {
            onSaved(await app.spends.perform(toast, action: undo, call))
            isSaving = false
        }
    }
}

private struct NewCategory: View {
    let onSaved: (Bool) -> Void
    private static let defaultIcon = "🏷️"
    @Environment(AppModel.self) private var app
    @State private var name = ""
    @State private var icon = defaultIcon
    @State private var isPicking = false
    @State private var isSaving = false
    @State private var problem: String?

    private var colour: String { Palette.next(used: app.categories.map(\.color)) }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            AddField("New category", label: "New category name", text: $name, isSaving: isSaving, add: add) {
                Button { isPicking = true } label: { Tile(icon: icon, color: colour) }
                    .buttonStyle(.press)
                    .accessibilityLabel("Pick an icon for the new category")
            }
            .disabled(isSaving)
            if let problem { ProblemText(problem) }
        }
        .onChange(of: name) { problem = nil }
        .sheet(isPresented: $isPicking) {
            IconSheet(selected: icon, color: colour) { icon = $0 }
        }
    }

    private func add() {
        guard !isSaving else { return }
        let new = name.trimmingCharacters(in: .whitespacesAndNewlines), icon = icon, colour = colour
        guard !CategoryName.isTooLong(new) else {
            problem = CategoryName.tooLong
            onSaved(false)
            return
        }
        isSaving = true
        Task {
            var refusal: String?
            let isDone = await app.spends.perform { client in
                // The server's own reason goes under the field; anything else becomes a toast.
                do { _ = try await client.addCategory(name: new, icon: icon, color: colour) } catch let error as APIError {
                    guard case .server(_, .some) = error else { throw error }
                    refusal = error.localizedDescription
                }
            }
            if isDone, refusal == nil {
                name = ""
                self.icon = Self.defaultIcon
            }
            problem = refusal
            onSaved(isDone && refusal == nil)
            isSaving = false
        }
    }
}
