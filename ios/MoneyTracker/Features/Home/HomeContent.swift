/// What Home shows. Until the month asked for has loaded that is the last one that did, so everything on screen is labelled with the page's own month.
nonisolated struct HomeContent: Equatable, Sendable {
    struct Page: Equatable, Sendable {
        let month: String
        /// Nil when it couldn't be loaded.
        let summary: Summary?
        let recent: [Txn]?
    }

    /// Nil until something has loaded.
    private(set) var page: Page?
    private var failedMonth: String?

    /// Whether there is nothing to show for the month asked for because loading it failed.
    func hasFailed(_ month: String) -> Bool { failedMonth == month }

    /// Takes both replies for a month at once. Nil is a reply that failed.
    mutating func receive(_ month: String, summary: Summary?, recent: [Txn]?) {
        guard summary != nil || recent != nil else {
            if page?.month != month { failedMonth = month }
            return
        }
        failedMonth = nil
        if let page, page.month == month, summary == nil || recent == nil {
            // Half a reply only fills what is missing: newer figures above older rows wouldn't agree.
            self.page = Page(month: month, summary: page.summary ?? summary, recent: page.recent ?? recent)
        } else {
            page = Page(month: month, summary: summary, recent: recent)
        }
    }
}

/// The category Home's peach card shows, and where the card leads.
nonisolated struct TopCategory: Equatable, Sendable {
    enum Destination: Equatable, Sendable {
        case spending(CategoryFilter)
        case review
    }

    let title: String
    let icon: String?
    let total: Int
    let caption: String
    /// Of the month's total. Nil when refunds make a percentage meaningless.
    let share: String?
    let destination: Destination

    /// Nil when no category has more spends than refunds.
    init?(_ summary: Summary) {
        guard let top = summary.topCategory else { return nil }
        icon = top.icon
        total = top.total
        share = Days.share(top.total, ofMonth: summary.total)
        if let id = top.categoryId {
            title = top.name?.capitalisedFirst ?? ""
            caption = "Top category"
            destination = .spending(.id(id))
        } else {
            let isWaiting = summary.reviewCount > 0
            title = "No category"
            caption = isWaiting ? "Sort in Review" : "Not sorted yet"
            destination = isWaiting ? .review : .spending(.uncategorised)
        }
    }

    /// What the card says instead when there is none.
    static func missing(_ summary: Summary, isCurrentMonth: Bool) -> String {
        summary.byCategory.isEmpty ? "No spends\(isCurrentMonth ? " yet" : "")" : "Only refunds\(isCurrentMonth ? " so far" : "")"
    }
}
