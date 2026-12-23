import SwiftUI

/// The spends that could have paid for an order, closest first.
struct LinkSheet: View {
    let order: Order
    let queue: ReviewQueue
    @State private var loadFailed = false
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SheetPage("Which spend paid for it?") {
            if let candidates = queue.candidates[order.id] {
                if candidates.isEmpty { note("No spend of \(Money.rupees(order.totalPaise)) within a week of this order.") }
                VStack(spacing: Spacing.tight) {
                    ForEach(candidates) { candidate in
                        OptionRow("\(candidate.title) · \(Money.rupees(candidate.amountPaise))", detail: detail(candidate)) {
                            dismiss()
                            queue.link(order, to: candidate, in: app)
                        } leading: {
                            Tile(icon: candidate.categoryIcon, color: candidate.categoryColor, size: .small)
                        }
                    }
                }
            } else if loadFailed {
                LoadFailed()
            } else {
                note("Looking…")
            }
        }
        .task(id: app.version) {
            do {
                try await queue.loadCandidates(for: order.id, from: app)
            } catch is CancellationError {
            } catch {
                loadFailed = true
            }
        }
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .textStyle(.detail)
            .foregroundStyle(.muted)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
    }

    private func detail(_ candidate: Candidate) -> String {
        let date = "\(Labels.day(String(candidate.txnAt.prefix(10)), today: app.today)) \(Labels.time(candidate.txnAt))"
        return "\(candidate.distance(from: order))\n\(date) · \(candidate.categoryName?.capitalisedFirst ?? "Uncategorised")"
    }
}

nonisolated extension Candidate {
    /// "Same day", "1 day later" or "3 days earlier"
    func distance(from order: Order) -> String {
        guard let paid = IST.date(String(txnAt.prefix(10))), let ordered = IST.date(String(order.orderedAt.prefix(10))),
              let days = IST.calendar.dateComponents([.day], from: ordered, to: paid).day, days != 0 else { return "Same day" }
        return "\(Labels.plural(abs(days), "day")) \(days > 0 ? "later" : "earlier")"
    }
}
