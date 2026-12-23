import SwiftUI

/// Loads what the filters ask for. Run `load` in a `.task(id:)`, which cancels the one before, so a late reply never replaces a newer one.
@Observable
final class ActivityLoader {
    private(set) var page: ActivityPage?
    /// Goes up when `page` changes: comparing two pages for every update of the screen would be slow.
    private(set) var changes = 0
    /// Whether the last change replaced the rows of other filters.
    private(set) var isOtherList = false
    private var failed: TxnFilter?
    @ObservationIgnored private var asked: TxnFilter?

    static let typingPause = Duration.milliseconds(300)
    /// The most the server sends. It stops at 500 unless asked for more.
    private static let limit = 2000

    /// Whether the rows on screen belong to other filters.
    func isStale(_ filter: TxnFilter) -> Bool { page.map { $0.filter != filter } ?? false }

    /// Whether there is nothing to show for these filters because loading them failed.
    func hasFailed(_ filter: TxnFilter) -> Bool { page?.filter != filter && failed == filter }

    func load(_ filter: TxnFilter, from app: AppModel) async {
        do {
            if let asked, !filter.search.isEmpty, filter.search != asked.search { try await Task.sleep(for: Self.typingPause) }
            asked = filter
            var request = filter
            request.limit = Self.limit
            let page = ActivityPage(filter: filter, txns: try await app.request { [request] in try await $0.transactions(request) })
            failed = nil
            guard page != self.page else { return }
            isOtherList = isStale(filter)
            self.page = page
            changes += 1
        } catch is CancellationError {
        } catch {
            failed = filter
        }
    }
}
