import CoreTransferable
import Foundation
import UniformTypeIdentifiers

nonisolated enum LedgerExport {
    static func expensesCSV(_ ledger: Ledger) -> String {
        let categories = names(ledger.categories.map { ($0.id, $0.name) })
        let people = names(ledger.people.map { ($0.id, $0.name) })
        let header = [
            "Date", "Category", "Amount VND", "Memo", "Paid by", "Entered by", "Major", "Fixed cost",
            "Original amount", "Currency", "Rate", "Rate date", "Id"
        ]
        let rows = ledger.expenses
            .filter { $0.deletedAt == nil }
            .sorted { ($0.day, $0.id) < ($1.day, $1.id) }
            .map { expense in
                [
                    expense.day.text,
                    categories[expense.categoryId] ?? expense.categoryId,
                    "\(expense.amountVND)",
                    expense.memo,
                    expense.paidBy.map { people[$0] ?? $0 } ?? "",
                    expense.enteredBy.map { people[$0] ?? $0 } ?? "",
                    expense.isMajor ? "yes" : "",
                    expense.fixedCostId == nil ? "" : "yes",
                    expense.original?.amount.plainText ?? "",
                    expense.original?.currency ?? "",
                    expense.original?.rate.plainText ?? "",
                    expense.original?.rateDay.text ?? "",
                    expense.id
                ]
            }
        return CSV.write([header] + rows)
    }

    static func categoriesCSV(_ ledger: Ledger) -> String {
        let rows = ledger.categories.sorted { $0.order < $1.order }.map {
            [$0.name, $0.symbol, $0.color.rawValue, $0.isArchived ? "yes" : "", $0.id]
        }
        return CSV.write([["Name", "Symbol", "Color", "Archived", "Id"]] + rows)
    }

    static func fixedCostsCSV(_ ledger: Ledger) -> String {
        let categories = names(ledger.categories.map { ($0.id, $0.name) })
        let people = names(ledger.people.map { ($0.id, $0.name) })
        let rows = ledger.fixedCosts.filter { $0.archivedAt == nil }.map { cost in
            [
                categories[cost.categoryId] ?? cost.categoryId,
                cost.memo,
                cost.asksForAmount ? "ask" : cost.prices.map { "\($0.from.text): \($0.amountVND)" }.joined(separator: "; "),
                "\(cost.dayOfMonth)",
                cost.start.text,
                cost.end?.text ?? "",
                cost.paidBy.map { people[$0] ?? $0 } ?? "",
                cost.id
            ]
        }
        return CSV.write([["Category", "Memo", "Amount VND", "Day of month", "Start", "End", "Paid by", "Id"]] + rows)
    }

    private static func names(_ pairs: [(String, String)]) -> [String: String] {
        Dictionary(pairs, uniquingKeysWith: { first, _ in first })
    }
}

nonisolated enum ExportKind: String, CaseIterable, Sendable {
    case expenses, categories, fixedCosts, moneyNote
}

nonisolated struct CSVExport: Transferable, Sendable {
    let kind: ExportKind
    let ledger: Ledger
    let day: Day

    var fileName: String {
        "Honey Money \(kind.rawValue) \(day.text).csv"
    }

    var text: String {
        switch kind {
        case .expenses: LedgerExport.expensesCSV(ledger)
        case .categories: LedgerExport.categoriesCSV(ledger)
        case .fixedCosts: LedgerExport.fixedCostsCSV(ledger)
        case .moneyNote: MoneyNoteExport.csv(ledger)
        }
    }

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { Data($0.text.utf8) }
            .suggestedFileName { $0.fileName }
    }
}

nonisolated struct BackupExport: Transferable, Sendable {
    let ledger: Ledger
    let day: Day

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .json) { try LedgerCoding.encode($0.ledger) }
            .suggestedFileName { "Honey Money backup \($0.day.text).json" }
    }
}
