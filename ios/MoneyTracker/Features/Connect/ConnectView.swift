import SwiftUI

/// Asks for the server's address. The app's first screen, and a sheet for changing the server, which needs a NavigationStack around it.
struct ConnectView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.isPresented) private var isSheet
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var textSize

    @State private var typed = ""
    @State private var problem: String?
    @State private var attempt: Task<Void, Never>?
    @State private var hasAppeared = false
    @FocusState private var isTyping: Bool

    private let check = ConnectionCheck()

    var body: some View {
        ScrollViewReader { scroller in
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.card) {
                    drawing
                    VStack(alignment: .leading, spacing: Spacing.small) {
                        Text(isSheet ? "Change server" : "Connect to your server")
                            .textStyle(.title)
                            .foregroundStyle(.ink)
                            .accessibilityAddTraits(.isHeader)
                        Text("Keep Tailscale connected on this iPhone.")
                            .textStyle(.body)
                            .foregroundStyle(.ink2)
                    }
                    VStack(alignment: .leading, spacing: Spacing.medium) {
                        field
                        if let problem {
                            Label(problem, systemImage: "exclamationmark.circle.fill")
                                .textStyle(.detail)
                                .foregroundStyle(.danger)
                                .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: -8)))
                        }
                    }
                    .id("field")
                }
                .padding(Spacing.page)
                .animation(motion, value: isTyping)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            // Keeps the field, and as much as fits of the message under it, above the keyboard.
            .onScrollGeometryChange(for: CGFloat.self) { $0.contentSize.height + $0.contentInsets.bottom } action: { _, _ in
                guard isTyping || problem != nil else { return }
                Task {
                    // The new part can't be scrolled to until the next frame is drawn.
                    try? await Task.sleep(for: .milliseconds(50))
                    withAnimation(motion) { scroller.scrollTo("field", anchor: .top) }
                }
            }
        }
        .background(.bg)
        .safeAreaBar(edge: .bottom) { connectButton }
        .toolbar {
            if isSheet {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") {
                        attempt?.cancel()
                        dismiss()
                    }
                }
            }
        }
        .interactiveDismissDisabled(attempt != nil)
        .onAppear {
            if let url = app.serverURL, typed.isEmpty { typed = (try? ServerAddress(url.absoluteString))?.text ?? "" }
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .pop) { hasAppeared = true }
        }
        .onDisappear { attempt?.cancel() }
    }

    private var motion: Animation { reduceMotion ? .easeInOut(duration: 0.2) : .glide }

    private var drawing: some View {
        let isSmall = textSize.isAccessibilitySize || isTyping
        return Image(.Art.walletSparkles)
            .resizable()
            .scaledToFit()
            .frame(height: isSmall ? 96 : 168)
            .scaleEffect(hasAppeared || reduceMotion ? 1 : 0.7)
            .opacity(hasAppeared ? 1 : 0)
            .padding(.vertical, isSmall ? Spacing.page : Spacing.section)
            .frame(maxWidth: .infinity)
            .background(.pastelMint, in: .rect(cornerRadius: Radius.card))
            .accessibilityHidden(true)
    }

    private var field: some View {
        TextField("Server name", text: $typed, prompt: Text(verbatim: "mini.your-tailnet.ts.net").foregroundStyle(.muted))
            .textStyle(.body)
            .foregroundStyle(.ink)
            .keyboardType(.URL)
            .textContentType(.URL)
            .autocorrectionDisabled()
            .textInputAutocapitalization(.never)
            .submitLabel(.go)
            .focused($isTyping)
            .onSubmit(connect)
            .onChange(of: typed) { withAnimation(motion) { problem = nil } }
            .disabled(attempt != nil)
            .padding(Spacing.page)
            .background(.sunken, in: .rect(cornerRadius: Radius.input))
            .contentShape(.rect)
            .onTapGesture { isTyping = true }
    }

    private var connectButton: some View {
        Button(action: connect) {
            Text("Connect")
                .textStyle(.body)
                .fontWeight(.semibold)
                .opacity(attempt == nil ? 1 : 0)
                .overlay { if attempt != nil { ProgressView().tint(.onAccent) } }
                .foregroundStyle(.onAccent)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.glassProminent)
        .controlSize(.extraLarge)
        .accessibilityLabel(attempt == nil ? "Connect" : "Connecting")
        .padding(.horizontal, Spacing.page)
        .padding(.vertical, Spacing.small)
    }

    private func connect() {
        guard attempt == nil else { return }
        isTyping = false
        withAnimation(motion) { problem = nil }
        attempt = Task {
            defer { attempt = nil }
            do {
                let address = try ServerAddress(typed)
                try await check(address)
                try Task.checkCancellation()
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .smooth) { app.connect(to: address.url) }
                if isSheet { dismiss() }
            } catch is CancellationError {
            } catch {
                show(error.localizedDescription)
            }
        }
    }

    private func show(_ message: String) {
        UINotificationFeedbackGenerator().notificationOccurred(.error)
        withAnimation(motion) { problem = message }
        var announcement = AttributedString(message)
        announcement.accessibilitySpeechAnnouncementPriority = .high
        AccessibilityNotification.Announcement(announcement).post()
    }
}
