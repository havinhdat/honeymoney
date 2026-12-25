import CryptoKit
import Foundation

nonisolated struct MoneyNoteImport: Sendable {
    private(set) var changes: [LedgerChange] = []
    private(set) var addedExpenses = 0
    private(set) var knownExpenses = 0
    private(set) var removedExpenses = 0
    private(set) var addedCategories = 0
    private(set) var changedExpenses = 0
    private(set) var addedFixedCosts: [FixedCost] = []
    private(set) var changedFixedCosts: [FixedCost] = []
    let skippedRows: Int

    private static let idPrefix = "mn-"
    private static let endlessDays = 365
    private static let recentlyEndedDays = 31

    @concurrent static func make(text: String, ledger: Ledger, today: Day, now: Date) async throws -> MoneyNoteImport {
        MoneyNoteImport(file: try MoneyNoteFile(text: text), ledger: ledger, today: today, now: now)
    }

    init(file: MoneyNoteFile, ledger: Ledger, today: Day, now: Date) {
        skippedRows = file.skipped
        let categoryIds = addCategories(for: file.rows, in: ledger)
        let sharedKeys = Self.keysOfSeveralSeries(file.rows)
        let series = addFixedCosts(for: file.rows, sharedKeys: sharedKeys, categoryIds: categoryIds, in: ledger, today: today)
        addExpenses(
            from: file.rows,
            sharedKeys: sharedKeys,
            categoryIds: categoryIds,
            series: series,
            in: ledger,
            today: today,
            now: now
        )
    }

    private mutating func addCategories(for rows: [MoneyNoteRow], in ledger: Ledger) -> [String: String] {
        var ids = Dictionary(ledger.categories.map { (Self.key($0.name), $0.id) }, uniquingKeysWith: { first, _ in first })
        let othersId = ledger.categories.first { $0.id == CategoryDefaults.othersId }?.id
        if let othersId { ids["nothing"] = othersId }
        var order = (ledger.categories.map(\.order).max() ?? -1) + 1
        let knownIds = Set(ledger.categories.map(\.id))
        var seen: Set<String> = othersId == nil ? [] : ["nothing"]
        for name in rows.map(\.category) where seen.insert(Self.key(name)).inserted {
            let possibleIds = [Self.idPrefix + Self.hash(Self.key(name)), Self.key(name).replacingOccurrences(of: " ", with: "-")]
            if let knownId = possibleIds.first(where: knownIds.contains) {
                ids[Self.key(name)] = knownId
            }
            guard ids[Self.key(name)] == nil else { continue }
            let colors = CategoryColor.allCases
            let category = Category(
                id: Self.idPrefix + Self.hash(Self.key(name)),
                name: name,
                symbol: Self.symbol(for: name),
                color: colors[order % colors.count],
                order: order
            )
            ids[Self.key(name)] = category.id
            changes.append(.putCategory(category))
            addedCategories += 1
            order += 1
        }
        return ids
    }

    private mutating func addFixedCosts(
        for rows: [MoneyNoteRow],
        sharedKeys: Set<String>,
        categoryIds: [String: String],
        in ledger: Ledger,
        today: Day
    ) -> [String: FixedCost] {
        let groups = Dictionary(grouping: rows.filter(\.isFixedCost)) { Self.seriesKey($0, sharedKeys: sharedKeys) }
        let horizon = rows.map(\.day).max()?.yearMonth
        var result: [String: FixedCost] = [:]
        for (key, group) in groups.sorted(by: { $0.key < $1.key }) {
            let id = Self.idPrefix + Self.hash(key)
            let known = ledger.fixedCosts.first { $0.id == id }
            if let known, known.isEditedByUser || known.archivedAt != nil {
                result[key] = known
                continue
            }
            let days = group.map(\.day).sorted()
            guard let first = days.first, let last = days.last,
                  known != nil || last >= today.adding(days: -Self.recentlyEndedDays),
                  let categoryId = categoryIds[Self.key(group[0].category)]
            else { continue }
            let isEndless = last.yearMonth == horizon && last > today.adding(days: Self.endlessDays)
            let dayOfMonth = Self.mostCommonDay(days)
            var cost = FixedCost(
                id: id,
                categoryId: categoryId,
                memo: group[0].memo,
                dayOfMonth: dayOfMonth,
                start: min(first, first.yearMonth.clampedDay(dayOfMonth)),
                end: isEndless ? nil : last,
                movesWeekendToMonday: Self.movesWeekend(days, dayOfMonth: dayOfMonth),
                createsAfter: known?.createsAfter ?? today
            )
            for row in group.sorted(by: { $0.day < $1.day }) where cost.prices.last?.amountVND != row.amountVND {
                cost.setAmount(row.amountVND, from: row.day.yearMonth)
            }
            result[key] = cost
            guard cost != known else { continue }
            if known == nil {
                addedFixedCosts.append(cost)
            } else {
                changedFixedCosts.append(cost)
            }
            changes.append(.putFixedCost(cost))
        }
        return result
    }

    private mutating func addExpenses(
        from rows: [MoneyNoteRow],
        sharedKeys: Set<String>,
        categoryIds: [String: String],
        series: [String: FixedCost],
        in ledger: Ledger,
        today: Day,
        now: Date
    ) {
        let known = Dictionary(ledger.expenses.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var seenIds: Set<String> = []
        var copies: [String: Int] = [:]
        for row in rows where row.day <= today {
            guard let categoryId = categoryIds[Self.key(row.category)] else { continue }
            let seriesKey = row.isFixedCost ? Self.seriesKey(row, sharedKeys: sharedKeys) : nil
            let cost = seriesKey.flatMap { series[$0] }
            let fixedCostId = cost?.id ?? seriesKey.map { Self.idPrefix + Self.hash($0) }
            let fixedId = cost.map { $0.expenseId(for: Self.month(of: row.day, dayOfMonth: $0.dayOfMonth)) }
            let id: String
            if let fixedId, !seenIds.contains(fixedId) {
                id = fixedId
            } else {
                let content = [row.day.text, row.category, "\(row.amountVND)", row.memo].joined(separator: "|")
                copies[content, default: 0] += 1
                id = Self.idPrefix + Self.hash(content + "|\(copies[content] ?? 1)")
            }
            seenIds.insert(id)
            if let current = known[id] {
                refresh(current, from: row, fixedCostId: fixedCostId, now: now)
                continue
            }
            var expense = Expense(
                id: id,
                amountVND: row.amountVND,
                day: row.day,
                categoryId: categoryId,
                memo: row.memo.replacingOccurrences(of: MoneyNoteFile.lineBreak, with: "\n"),
                fixedCostId: fixedCostId,
                createdAt: now
            )
            if !row.isFixedCost { expense.applyMajorLimit(ledger.majorLimit) }
            changes.append(.addExpense(expense))
            addedExpenses += 1
        }
        removeRowsMissingFromFile(rows, seenIds: seenIds, ledger: ledger, now: now)
    }

    private mutating func refresh(_ current: Expense, from row: MoneyNoteRow, fixedCostId: String?, now: Date) {
        var changed = current
        if current.deletedAt != nil && current.updatedBy == nil {
            changed.deletedAt = nil
        }
        if current.isUntouched && changed.deletedAt == nil {
            changed.amountVND = row.amountVND
            changed.day = row.day
            changed.fixedCostId = current.fixedCostId ?? fixedCostId
        }
        guard changed != current else {
            knownExpenses += 1
            return
        }
        changed.updatedAt = now
        changed.updatedBy = nil
        changes.append(.updateExpense(from: current, to: changed))
        changedExpenses += 1
    }

    private mutating func removeRowsMissingFromFile(_ rows: [MoneyNoteRow], seenIds: Set<String>, ledger: Ledger, now: Date) {
        guard let first = rows.map(\.day).min(), let last = rows.map(\.day).max() else { return }
        let editedCostIds = Set(ledger.fixedCosts.filter(\.isEditedByUser).map(\.id))
        for expense in ledger.expenses
        where expense.id.hasPrefix(Self.idPrefix) && expense.deletedAt == nil && expense.isUntouched
            && expense.day >= first && expense.day <= last && !seenIds.contains(expense.id)
            && !(expense.fixedCostId.map(editedCostIds.contains) ?? false) {
            var removed = expense
            removed.deletedAt = now
            removed.updatedAt = now
            removed.updatedBy = nil
            changes.append(.updateExpense(from: expense, to: removed))
            removedExpenses += 1
        }
    }

    private static func key(_ name: String) -> String {
        name.lowercased().trimmingCharacters(in: .whitespaces)
    }

    private static func seriesKey(_ row: MoneyNoteRow, sharedKeys: Set<String> = []) -> String {
        let shared = key(row.category) + "|" + key(row.memo)
        return sharedKeys.contains(shared) ? shared + "|\(row.amountVND)" : shared
    }

    private static func keysOfSeveralSeries(_ rows: [MoneyNoteRow]) -> Set<String> {
        Set(Dictionary(grouping: rows.filter(\.isFixedCost)) { seriesKey($0) }
            .filter { Set($0.value.map(\.day)).count < $0.value.count }
            .keys)
    }

    private static func hash(_ text: String) -> String {
        SHA256.hash(data: Data(text.utf8)).prefix(12).map { String(format: "%02x", $0) }.joined()
    }

    private static func mostCommonDay(_ days: [Day]) -> Int {
        let counts = Dictionary(grouping: days, by: \.day).mapValues(\.count)
        return counts.max { $0.value == $1.value ? $0.key > $1.key : $0.value < $1.value }?.key ?? 1
    }

    private static func movesWeekend(_ days: [Day], dayOfMonth: Int) -> Bool {
        let moved = days.filter { $0.day != $0.yearMonth.clampedDay(dayOfMonth).day }
        return !moved.isEmpty && moved.allSatisfy {
            month(of: $0, dayOfMonth: dayOfMonth).clampedDay(dayOfMonth).weekendMovedToMonday == $0
        }
    }

    private static func month(of day: Day, dayOfMonth: Int) -> YearMonth {
        dayOfMonth > 26 && day.day <= 2 ? day.yearMonth.adding(months: -1) : day.yearMonth
    }

    private static func symbol(for name: String) -> String {
        let symbols = ["tip": "banknote", "típ": "banknote", "an linh tinh": "carrot", "baby care": "stroller"]
        return symbols[key(name)] ?? "tag"
    }
}
