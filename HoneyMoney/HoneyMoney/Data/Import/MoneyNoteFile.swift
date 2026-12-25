import Foundation

nonisolated enum ImportError: Error, Equatable {
    case notMoneyNote
    case unreadable
    case invalidRow(Int)
}

nonisolated struct MoneyNoteRow: Hashable, Sendable {
    let day: Day
    let category: String
    let amountVND: Int
    let memo: String
    let isFixedCost: Bool
}

nonisolated struct MoneyNoteFile: Sendable {
    static let header = ["Date", "Category", "Amount", "Memo", "Type", "Fixed Cost"]
    static let expenseType = "Expense"
    static let fixedCostMark = "Fixed Cost"
    static let lineBreak = "\\n"

    let rows: [MoneyNoteRow]
    let skipped: Int

    init(text: String) throws {
        let table = CSV.parse(text)
        guard table.first == Self.header else {
            throw ImportError.notMoneyNote
        }
        var rows: [MoneyNoteRow] = []
        var skipped = 0
        for (index, fields) in table.enumerated().dropFirst() {
            guard fields.count == 6,
                  let day = Day(text: fields[0], separator: "/"),
                  let amount = Decimal(string: fields[2], locale: Locale(identifier: "en_US_POSIX"))
            else { throw ImportError.invalidRow(index + 1) }
            guard fields[4] == Self.expenseType, amount < 0 else {
                skipped += 1
                continue
            }
            rows.append(MoneyNoteRow(
                day: day,
                category: fields[1].trimmingCharacters(in: .whitespaces),
                amountVND: Money.convertToVND(-amount, rate: 1) ?? 0,
                memo: fields[3].trimmingCharacters(in: .whitespaces),
                isFixedCost: !fields[5].isEmpty
            ))
        }
        self.rows = rows
        self.skipped = skipped
    }
}
