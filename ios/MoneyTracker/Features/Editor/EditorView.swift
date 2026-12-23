import SwiftUI

/// Presented as a sheet, in a navigation stack of its own.
struct EditorView: View {
    let draft: EditorDraft
    @Environment(AppModel.self) private var app

    var body: some View { EditorPage(draft: draft, now: app.now()) }
}

private struct EditorPage: View {
    private enum Write { case save, delete }

    private static let learnToggle = "learn"

    private let draft: EditorDraft
    @State private var opened: EditorForm
    @State private var form: EditorForm
    @State private var suggestions: [MerchantSuggestion] = []
    @State private var writing: Write?
    @State private var error: String?
    @State private var isConfirmingClose = false
    @State private var saved = 0
    @State private var failed = 0
    @FocusState private var focus: EditorForm.Field?
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(draft: EditorDraft, now: Date) {
        self.draft = draft
        let opened = EditorForm(draft, now: now)
        _opened = State(initialValue: opened)
        _form = State(initialValue: opened)
    }

    var body: some View {
        ScrollViewReader { page in
            ScrollView {
                fields.disabled(writing != nil).padding(.horizontal, Spacing.page).padding(.vertical, Spacing.small)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: focus) {
                // Its suggestions go under it, and only the top of the page has room for them.
                if focus == .merchant, form.isNew { withAnimation(reduceMotion ? nil : .smooth) { page.scrollTo(EditorForm.Field.merchant, anchor: .top) } }
            }
            .onScrollGeometryChange(for: CGFloat.self, of: \.contentInsets.bottom) { old, new in
                // The system only makes room for the cursor, not for the whole field.
                if focus == .note, new > old { withAnimation(reduceMotion ? nil : .smooth) { page.scrollTo(EditorForm.Field.note) } }
            }
            .onChange(of: form.canLearn) {
                if form.canLearn { withAnimation(reduceMotion ? nil : .smooth) { page.scrollTo(Self.learnToggle) } }
            }
        }
        .safeAreaBar(edge: .bottom) { bar }
        .navigationTitle(form.isNew ? "Add spend" : "Edit spend")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Close", systemImage: "xmark", action: close)
                    .disabled(writing != nil)
                    .confirmationDialog(form.isNew ? "Discard this spend?" : "Discard your changes?", isPresented: $isConfirmingClose, titleVisibility: .visible) {
                        Button("Discard", role: .destructive) { app.closeEditor(draft) }
                        Button("Keep editing", role: .cancel) {}
                    }
            }
        }
        // At full height the sheet isn't glass but a grey that the sunken boxes disappear on in the dark.
        .containerBackground(.bg, for: .navigation)
        .presentationDetents([.large])
        // A save that fails needs the form to come back to.
        .swipeToDismissBlocked(writing != nil || isChanged) { if writing == nil { isConfirmingClose = true } }
        .sensoryFeedback(.success, trigger: saved)
        .sensoryFeedback(.error, trigger: failed)
        .onChange(of: form) { error = nil }
        .onAppear {
            if form.isNew { focus = .amount }
        }
        .task(id: form.merchant) {
            guard form.isNew else { return }
            let text = form.merchant.trimmingCharacters(in: .whitespacesAndNewlines)
            do {
                try await Task.sleep(for: .milliseconds(150))
                suggestions = try await app.request { try await $0.merchants(matching: text) }
            } catch {}
        }
    }

    private var motion: Animation { reduceMotion ? .easeOut(duration: 0.2) : .smooth }
    private var isChanged: Bool { form.differs(from: opened) }

    private func close() {
        if isChanged { isConfirmingClose = true } else { app.closeEditor(draft) }
    }

    private var fields: some View {
        VStack(alignment: .leading, spacing: 24) {
            amount
            KindPicker(kinds: form.kinds, kind: $form.kind)
            shop.id(EditorForm.Field.merchant)
            EditorSection(title: "When") { WhenPicker(when: $form.when, today: app.today) }
            if form.kind != .excluded { category }
            EditorSection(title: "Note") {
                TextField("Note", text: $form.note, prompt: Text("Optional").foregroundStyle(.muted))
                    .accessibilityLabel("Note")
                    .focused($focus, equals: .note)
                    .submitLabel(.done)
                    .fieldBox()
            }
            .id(EditorForm.Field.note)
            if !form.isNew {
                Button("Delete spend", action: delete)
                    .buttonStyle(.text(.danger))
                    .opacity(writing == .delete ? 0 : 1)
                    .overlay { if writing == .delete { ProgressView() } }
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel("Delete spend")
            }
        }
        .animation(motion, value: form.kind)
        .animation(motion, value: form.categoryId)
    }

    private var amount: some View {
        let color = form.kind == .excluded ? nil : app.category(form.categoryId)?.color
        return AmountField(text: $form.amount) { focus = .merchant }
            .focused($focus, equals: .amount)
            .card(color.map { .tint($0) } ?? .sunken)
            .contentShape(.rect)
            .onTapGesture { focus = .amount }
    }

    private var shop: some View {
        EditorSection(title: "Where") {
            TextField("Where", text: $form.merchant, prompt: Text("Swiggy, petrol pump, …").foregroundStyle(.muted))
                .accessibilityLabel("Where")
                .focused($focus, equals: .merchant)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .fieldBox()
            let matches = form.matching(suggestions)
            if form.isNew, focus == .merchant, !matches.isEmpty {
                MerchantSuggestions(suggestions: matches) {
                    form.pick($0)
                    focus = nil
                }
                .transition(.opacity)
            }
            if form.draft.orderId != nil { EditorHint(text: "This spend will be linked to the order you picked in Review.") }
        }
    }

    private var category: some View {
        EditorSection(title: "Category") {
            CategoryChips(selected: form.categoryId) { form.categoryId = $0 }
                .sensoryFeedback(.selection, trigger: form.categoryId)
            if form.canLearn, let merchant = draft.txn?.merchant {
                LearnToggle(merchant: merchant, isOn: $form.learn).id(Self.learnToggle).transition(.opacity)
            }
        }
    }

    // MARK: Saving

    private var bar: some View {
        let title = form.isNew ? "Add spend" : "Save changes"
        return VStack(alignment: .leading, spacing: Spacing.small) {
            if let error {
                Text(error)
                    .textStyle(.detail)
                    .fontWeight(.medium)
                    .foregroundStyle(.danger)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
            }
            GlassEffectContainer(spacing: Spacing.small) {
                HStack(spacing: Spacing.small) {
                    if let focus { keyboardButton(focus) }
                    Button(action: save) {
                        Text(title)
                            .textStyle(.body)
                            .fontWeight(.bold)
                            .opacity(writing == .save ? 0 : 1)
                            .overlay { if writing == .save { ProgressView() } }
                            .frame(maxWidth: .infinity, minHeight: 36)
                    }
                    .buttonStyle(.glassProminent)
                    .foregroundStyle(.onAccent)
                    .disabled(writing != nil)
                    .accessibilityLabel(title)
                    .accessibilityValue(writing == .save ? "Saving" : "")
                }
            }
        }
        // Any larger and it would leave no room for the field above the keyboard.
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .padding(.horizontal, Spacing.page)
        .padding(.vertical, Spacing.small)
        .animation(motion, value: focus)
        .animation(.easeOut(duration: 0.2), value: error)
    }

    /// The number pad has no return key.
    private func keyboardButton(_ field: EditorForm.Field) -> some View {
        let goesOn = field == .amount && form.merchant.isEmpty
        return Button { focus = goesOn ? .merchant : nil } label: {
            Label(goesOn ? "Next field" : "Hide keyboard", systemImage: goesOn ? "arrow.down" : "keyboard.chevron.compact.down")
                .labelStyle(.iconOnly)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 28, height: 36)
        }
        .buttonStyle(.glass)
    }

    private func save() {
        guard writing == nil else { return }
        if let problem = form.problem {
            focus = problem.field
            return show(problem.message)
        }
        let form = form
        write(.save) {
            if let txn = draft.txn { try await app.spends.save(txn, form.changes(to: txn)) }
            else if let new = form.newTxn { try await app.spends.create(new) }
        }
    }

    private func delete() {
        guard writing == nil, let txn = draft.txn else { return }
        write(.delete) {
            try await app.spends.delete(txn)
            app.closeReceipt(txn.id)
        }
    }

    private func write(_ kind: Write, _ work: @escaping () async throws -> Void) {
        focus = nil
        error = nil
        writing = kind
        Task {
            do {
                try await work()
                saved += 1
                app.closeEditor(draft)
            } catch is CancellationError {
                writing = nil
            } catch {
                writing = nil
                show(error.localizedDescription)
            }
        }
    }

    private func show(_ message: String) {
        error = message
        failed += 1
        var announcement = AttributedString(message)
        announcement.accessibilitySpeechAnnouncementPriority = .high
        AccessibilityNotification.Announcement(announcement).post()
    }
}
