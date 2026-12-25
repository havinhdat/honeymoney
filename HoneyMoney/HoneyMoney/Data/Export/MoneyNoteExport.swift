import Foundation

nonisolated enum MoneyNoteExport {
    static func csv(_ ledger: Ledger) -> String {
        let categories = Dictionary(ledger.categories.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
        let rows = ledger.expenses
            .filter { $0.deletedAt == nil && $0.amountVND > 0 }
            .sorted { ($0.day, $0.id) < ($1.day, $1.id) }
            .map { expense in
                [
                    expense.day.text.replacingOccurrences(of: "-", with: "/"),
                    categories[expense.categoryId] ?? expense.categoryId,
                    "-\(expense.amountVND)",
                    expense.memo.replacingOccurrences(of: "\n", with: MoneyNoteFile.lineBreak),
                    MoneyNoteFile.expenseType,
                    expense.fixedCostId == nil ? "" : MoneyNoteFile.fixedCostMark
                ]
            }
        return CSV.lines([MoneyNoteFile.header] + rows, ending: "\n")
    }
}
