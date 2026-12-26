import CoreTransferable
import Foundation
import UniformTypeIdentifiers

nonisolated struct MoneyNoteExport: Transferable, Sendable {
    let ledger: Ledger
    let day: Day

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { Data(text($0.ledger).utf8) }
            .suggestedFileName { "Honey Money for MoneyNote \($0.day.text).csv" }
    }

    static func text(_ ledger: Ledger) -> String {
        let expenses = ledger.expenses
            .filter { $0.deletedAt == nil && $0.amountVND > 0 }
            .sorted { ($0.day, $0.id) < ($1.day, $1.id) }
        let fixedCosts = MoneyNoteFixedCost.assign(from: ledger)
        let usedCategoryIds = Set(expenses.map(\.categoryId)).union(fixedCosts.values.map(\.categoryId))
        let categories = ledger.categories
            .filter { !$0.isArchived || usedCategoryIds.contains($0.id) }
            .sorted { $0.order < $1.order }
        let moneyNoteCategories = MoneyNoteCategory.assign(to: categories)
        return [
            section("DAILY_DATAS", expenseColumns, expenses.map { row($0, moneyNoteCategories, fixedCosts) }),
            section("CATEGORIES", categoryColumns, categories.enumerated().compactMap { index, category in
                moneyNoteCategories[category.id].map { row(category, $0, position: index + 1) }
            }),
            section("FIXED_COST_SETTINGS", fixedCostColumns, fixedCosts.values.sorted { $0.id < $1.id }.map {
                row($0, moneyNoteCategories, stamp: stamp(expenses.last?.updatedAt ?? .distantPast))
            }),
            section("ACCOUNT_BOOKINGS", bookColumns, [book]),
            section("BUDGET_SETTINGS", budgetColumns, [])
        ].joined(separator: "\n\n\n")
    }

    private static let stampStyle = Date.ISO8601FormatStyle(
        timeZoneSeparator: .colon,
        includingFractionalSeconds: true,
        timeZone: TimeZone(identifier: "Asia/Ho_Chi_Minh") ?? .current
    )
    private static let expenseType = "0"
    private static let monthly = "6"
    private static let bookId = "1"
    private static let noCategoryId = -1
    private static let expenseColumns = [
        "inputDateString", "amount", "memo", "categoryId", "type", "createdAt", "updatedAt", "fixedCostSettingId", "accountingId"
    ]
    private static let categoryColumns = ["id", "name", "icon", "color", "type", "index", "accountingId", "originId"]
    private static let fixedCostColumns = [
        "id", "startDate", "endDate", "title", "amount", "categoryId", "frequency", "type", "createdAt", "updatedAt",
        "lastInsertedToDailyData", "dayOffOption", "accountingId"
    ]
    private static let bookColumns = [
        "id", "name", "dayStartMonth", "monthStartYear", "dayStartCalendar", "startDateOfMonthOption", "themeIndex",
        "initialBalance", "isInitialBalanceVisible", "currency", "selectedMonthOption", "includeUnbudgetedExpenses", "selected"
    ]
    private static let book = [bookId, "Accounting Book", "1", "1", "2", "0", "11", "0", "0", "4", "0", "1", "1"]
    private static let budgetColumns = ["id", "isForThisMonth", "time", "amount", "tempCategoryId", "accountingId"]

    private static func row(
        _ expense: Expense,
        _ categories: [String: MoneyNoteCategory],
        _ fixedCosts: [String: MoneyNoteFixedCost]
    ) -> [String] {
        [
            dayText(expense.day),
            "\(expense.amountVND)",
            expense.memo,
            "\(categories[expense.categoryId]?.id ?? noCategoryId)",
            expenseType,
            stamp(expense.createdAt),
            stamp(expense.updatedAt),
            "\(expense.fixedCostId.flatMap { fixedCosts[$0]?.id } ?? 0)",
            bookId
        ]
    }

    private static func row(_ category: Category, _ match: MoneyNoteCategory, position: Int) -> [String] {
        ["\(match.id)", category.name, match.icon, match.color, expenseType, "\(position)", bookId, "\(match.id)"]
    }

    private static func row(_ cost: MoneyNoteFixedCost, _ categories: [String: MoneyNoteCategory], stamp: String) -> [String] {
        [
            "\(cost.id)",
            dayText(cost.start),
            cost.end.map(dayText) ?? "",
            cost.title,
            "\(cost.amountVND)",
            "\(categories[cost.categoryId]?.id ?? noCategoryId)",
            monthly,
            expenseType,
            stamp,
            stamp,
            dayText(cost.lastAdded),
            cost.movesWeekendToMonday ? "2" : "0",
            bookId
        ]
    }

    private static func section(_ name: String, _ columns: [String], _ rows: [[String]]) -> String {
        (["#" + name] + ([columns] + rows).map(line)).joined(separator: "\n")
    }

    private static func line(_ fields: [String]) -> String {
        CSV.lines([fields], ending: "").replacingOccurrences(of: "\n", with: MoneyNoteFile.lineBreak)
    }

    private static func dayText(_ day: Day) -> String {
        "\(day.year)/\(day.month)/\(day.day)"
    }

    private static func stamp(_ date: Date) -> String {
        date.formatted(stampStyle)
    }
}
