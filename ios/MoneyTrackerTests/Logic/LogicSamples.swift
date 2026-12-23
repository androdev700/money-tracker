import Foundation
@testable import MoneyTracker

nonisolated enum LogicSamples {
    static let today = "2026-10-14" // Wednesday

    static func october(_ day: String, _ total: Int = 100) -> Summary.DayTotal { .init(day: "2026-10-\(day)", total: total) }

    static func summary(_ month: String = "2026-10", total: Int = 0, prevTotal: Int = 0, prevToDate: Int? = nil,
                        byCategory: [Summary.CategoryTotal] = [], byDay: [Summary.DayTotal] = []) -> Summary {
        Summary(month: month, total: total, prevTotal: prevTotal, prevToDate: prevToDate, byCategory: byCategory, byDay: byDay, excludedCount: 0, reviewCount: 0)
    }

    static func category(_ id: Int?, _ total: Int, count: Int = 1) -> Summary.CategoryTotal {
        .init(categoryId: id, name: nil, icon: nil, color: nil, total: total, count: count)
    }

    static func txn(_ id: Int = 1, at: String = "2026-10-13T10:00", paise: Int = 10_000, kind: Txn.Kind = .spend,
                    category: Int? = 1, icon: String? = "🍜", duplicateOf: Int? = nil) -> Txn {
        Txn(id: id, source: .manual, txnAt: at, amountPaise: paise, merchant: "Corner Shop", merchantKey: "cornershop", categoryId: category,
            kind: kind, needsReview: false, userEdited: false, duplicateOf: duplicateOf, categoryIcon: icon)
    }

    static func instant(_ iso: String) -> Date { try! Date(iso, strategy: .iso8601) }
}
