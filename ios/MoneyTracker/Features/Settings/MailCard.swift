import SwiftUI

struct MailCard: View {
    let job: MailJob
    @Environment(AppModel.self) private var app
    @Environment(\.dynamicTypeSize) private var textSize

    private var isSyncing: Bool { job.running == .sync || app.status?.syncing == true }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.page) {
            SectionHeading("Gmail sync")
            VStack(spacing: 0) {
                account
                lastSync
                smartParsing
            }
            ButtonRow {
                Button { job.start(.sync) } label: { label(isSyncing ? "Syncing…" : "Sync now", isBusy: isSyncing).tint(.onAccent) }
                    .buttonStyle(.pill(fillsWidth: true))
                    .disabled(job.running != nil || isSyncing)
                Button { job.start(.reread) } label: {
                    label(job.running == .reread ? "Re-reading…" : "Re-read all emails", isBusy: job.running == .reread)
                }
                .buttonStyle(.pill(.page, fillsWidth: true))
                .disabled(job.running != nil)
            }
            if let outcome = job.outcome {
                Text(outcome.text)
                    .textStyle(.detail)
                    .foregroundStyle(outcome.isFailure ? .danger : .ink2)
                    .textSelection(.enabled)
                    .transition(.opacity)
            }
        }
        .card()
        .animation(.smooth, value: job.outcome)
        .sensoryFeedback(trigger: job.outcome) { _, outcome in outcome.map { $0.isFailure ? .error : .success } }
        .onChange(of: job.outcome) { if let text = job.outcome?.text { AccessibilityNotification.Announcement(text).post() } }
        .onDisappear(perform: job.forgetOutcome)
        // Nothing says when a sync that the server started itself is done.
        .task(id: app.status?.syncing) {
            while app.status?.syncing == true, (try? await Task.sleep(for: .seconds(5))) != nil {
                await app.refreshAndWait()
            }
        }
    }

    private func label(_ text: String, isBusy: Bool) -> some View {
        HStack(spacing: Spacing.small) {
            if isBusy { ProgressView().controlSize(.small).accessibilityHidden(true) }
            // Half the card is just too narrow for the longer one, which then takes a little more.
            Text(text).fixedSize(horizontal: !textSize.isAccessibilitySize, vertical: false)
        }
    }

    @ViewBuilder private var account: some View {
        if let gmail = app.status?.gmail {
            if gmail.configured {
                MailRow("Account", Text(gmail.user), detail: "Label “\(gmail.label)”")
            } else {
                MailRow("Account", Text("Not configured").foregroundStyle(.danger), detail: "Set it in .env")
            }
        } else {
            MailRow("Account", Text("…"))
        }
    }

    @ViewBuilder private var lastSync: some View {
        if let last = app.status?.lastSync {
            let result = last.ok ? Text("OK").foregroundStyle(.good) : Text("failed").foregroundStyle(.danger)
            MailRow("Last sync", Text("\(Labels.ago(last.at, now: app.now())) · \(result)"), detail: last.ok ? nil : last.error, isFailure: true)
        } else {
            MailRow("Last sync", Text(app.status == nil ? "…" : "Never"))
        }
    }

    @ViewBuilder private var smartParsing: some View {
        if let ollama = app.status?.ollama {
            if ollama.available {
                MailRow("Smart parsing", Text("On").foregroundStyle(.good), detail: "\(ollama.model) on Ollama")
            } else {
                MailRow("Smart parsing", Text("Off"), detail: "Regex only" + (ollama.enabled ? " (Ollama or \(ollama.model) not found)" : ""))
            }
        } else {
            MailRow("Smart parsing", Text("…"))
        }
    }
}

private struct MailRow: View {
    let name: String
    let value: Text
    let detail: String?
    let isFailure: Bool
    @Environment(\.dynamicTypeSize) private var textSize

    init(_ name: String, _ value: Text, detail: String? = nil, isFailure: Bool = false) {
        self.name = name
        self.value = value
        self.detail = detail
        self.isFailure = isFailure
    }

    var body: some View {
        let isStacked = textSize.isAccessibilitySize
        AdaptiveStack(spacing: Spacing.page, stackedSpacing: Spacing.tight) {
            Text(name).foregroundStyle(.muted).layoutPriority(1)
            VStack(alignment: isStacked ? .leading : .trailing, spacing: 2) {
                value.fontWeight(.semibold)
                if let detail { Text(detail).foregroundStyle(isFailure ? .danger : .muted) }
            }
            .multilineTextAlignment(isStacked ? .leading : .trailing)
            .frame(maxWidth: .infinity, alignment: isStacked ? .leading : .trailing)
        }
        .textStyle(.detail)
        .padding(.vertical, Spacing.medium)
        .overlay(alignment: .bottom) { Color.line.frame(height: 1) }
        .accessibilityElement(children: .combine)
    }
}
