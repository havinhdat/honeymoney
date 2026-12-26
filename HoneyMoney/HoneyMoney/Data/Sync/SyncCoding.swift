import Foundation

nonisolated enum SyncCoding {
    private static let updatedAtKey = "updatedAt"

    static let plainKeys: [SyncKind: [String]] = [
        .expense: [
            "day", "categoryId", "paidBy", "enteredBy", "isMajor", "isMajorChosenByUser", "fixedCostId",
            "createdAt", updatedAtKey, "updatedBy", "deletedAt"
        ],
        .category: ["symbol", "color", "order", "archivedAt", updatedAtKey],
        .fixedCost: [
            "categoryId", "asksForAmount", "dayOfMonth", "start", "end", "paidBy", "movesWeekendToMonday",
            "createsAfter", "archivedAt", "isEditedByUser", updatedAtKey
        ],
        .person: [updatedAtKey],
        .settings: ["majorLimit", "ownerId", updatedAtKey]
    ]

    static let encryptedKeys: [SyncKind: [String]] = [
        .expense: ["amountVND", "memo", "originalAmount", "originalCurrency", "originalRate", "originalRateDay"],
        .category: ["name"],
        .fixedCost: ["memo", "prices"],
        .person: ["name"],
        .settings: []
    ]

    static func encode(_ record: SyncRecord) throws -> SyncFields {
        var fields = SyncFields(kind: record.item.kind, recordName: record.item.recordName)
        fields.plain[updatedAtKey] = date(record.updatedAt)
        switch record.item {
        case .expense(let expense): encode(expense, into: &fields)
        case .category(let category): encode(category, into: &fields)
        case .fixedCost(let cost): try encode(cost, into: &fields)
        case .person(let person): fields.encrypted["name"] = .text(person.name)
        case .settings(let settings):
            fields.plain["majorLimit"] = .number(Int64(settings.majorLimit))
            fields.plain["ownerId"] = settings.ownerId.map(SyncValue.text)
        }
        return fields
    }

    static func decode(_ fields: SyncFields) throws -> SyncRecord {
        guard let (kind, id) = SyncKind.parse(fields.recordName), kind == fields.kind else {
            throw SyncFieldError.invalidField("recordName")
        }
        let reader = SyncFieldReader(plain: fields.plain, encrypted: fields.encrypted)
        let item: SyncItem = switch kind {
        case .expense: .expense(try expense(id: id, reader))
        case .category: .category(try category(id: id, reader))
        case .fixedCost: .fixedCost(try fixedCost(id: id, reader))
        case .person: .person(Person(id: id, name: try reader.text("name")))
        case .settings: .settings(HouseholdSettings(majorLimit: try reader.number("majorLimit"), ownerId: reader.optionalText("ownerId")))
        }
        return SyncRecord(item, updatedAt: try reader.date(updatedAtKey))
    }

    static func isSameContent(_ first: SyncItem, _ second: SyncItem) throws -> Bool {
        var left = try encode(SyncRecord(first, updatedAt: .distantPast))
        var right = try encode(SyncRecord(second, updatedAt: .distantPast))
        for key in [updatedAtKey, "updatedBy"] {
            left.plain[key] = nil
            right.plain[key] = nil
        }
        return left == right
    }

    private static func encode(_ expense: Expense, into fields: inout SyncFields) {
        fields.encrypted["amountVND"] = .number(Int64(expense.amountVND))
        fields.encrypted["memo"] = .text(expense.memo)
        if let original = expense.original {
            fields.encrypted["originalAmount"] = .text(original.amount.plainText)
            fields.encrypted["originalCurrency"] = .text(original.currency)
            fields.encrypted["originalRate"] = .text(original.rate.plainText)
            fields.encrypted["originalRateDay"] = .text(original.rateDay.text)
        }
        fields.plain["day"] = .text(expense.day.text)
        fields.plain["categoryId"] = .text(expense.categoryId)
        fields.plain["paidBy"] = expense.paidBy.map(SyncValue.text)
        fields.plain["enteredBy"] = expense.enteredBy.map(SyncValue.text)
        fields.plain["isMajor"] = flag(expense.isMajor)
        fields.plain["isMajorChosenByUser"] = flag(expense.isMajorChosenByUser)
        fields.plain["fixedCostId"] = expense.fixedCostId.map(SyncValue.text)
        fields.plain["createdAt"] = date(expense.createdAt)
        fields.plain["updatedBy"] = expense.updatedBy.map(SyncValue.text)
        fields.plain["deletedAt"] = expense.deletedAt.map(date)
    }

    private static func expense(id: String, _ reader: SyncFieldReader) throws -> Expense {
        var expense = Expense(
            id: id,
            amountVND: try reader.number("amountVND"),
            day: try reader.day("day"),
            categoryId: try reader.text("categoryId"),
            memo: try reader.text("memo"),
            paidBy: reader.optionalText("paidBy"),
            enteredBy: reader.optionalText("enteredBy"),
            isMajor: try reader.flag("isMajor"),
            isMajorChosenByUser: try reader.flag("isMajorChosenByUser"),
            original: try original(reader),
            fixedCostId: reader.optionalText("fixedCostId"),
            createdAt: try reader.date("createdAt"),
            deletedAt: reader.optionalDate("deletedAt")
        )
        expense.updatedAt = try reader.date(updatedAtKey)
        expense.updatedBy = reader.optionalText("updatedBy")
        return expense
    }

    private static func original(_ reader: SyncFieldReader) throws -> OriginalAmount? {
        guard reader.optionalText("originalAmount") != nil else { return nil }
        return OriginalAmount(
            amount: try reader.decimal("originalAmount"),
            currency: try reader.text("originalCurrency"),
            rate: try reader.decimal("originalRate"),
            rateDay: try reader.day("originalRateDay")
        )
    }

    private static func encode(_ category: Category, into fields: inout SyncFields) {
        fields.encrypted["name"] = .text(category.name)
        fields.plain["symbol"] = .text(category.symbol)
        fields.plain["color"] = .text(category.color.rawValue)
        fields.plain["order"] = .number(Int64(category.order))
        fields.plain["archivedAt"] = category.archivedAt.map(date)
    }

    private static func category(id: String, _ reader: SyncFieldReader) throws -> Category {
        guard let color = CategoryColor(rawValue: try reader.text("color")) else { throw SyncFieldError.invalidField("color") }
        return Category(
            id: id,
            name: try reader.text("name"),
            symbol: try reader.text("symbol"),
            color: color,
            order: try reader.number("order"),
            archivedAt: reader.optionalDate("archivedAt")
        )
    }

    private static func encode(_ cost: FixedCost, into fields: inout SyncFields) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        fields.encrypted["memo"] = .text(cost.memo)
        fields.encrypted["prices"] = .text(String(decoding: try encoder.encode(cost.prices), as: UTF8.self))
        fields.plain["categoryId"] = .text(cost.categoryId)
        fields.plain["asksForAmount"] = flag(cost.asksForAmount)
        fields.plain["dayOfMonth"] = .number(Int64(cost.dayOfMonth))
        fields.plain["start"] = .text(cost.start.text)
        fields.plain["end"] = cost.end.map { .text($0.text) }
        fields.plain["paidBy"] = cost.paidBy.map(SyncValue.text)
        fields.plain["movesWeekendToMonday"] = flag(cost.movesWeekendToMonday)
        fields.plain["createsAfter"] = cost.createsAfter.map { .text($0.text) }
        fields.plain["archivedAt"] = cost.archivedAt.map(date)
        fields.plain["isEditedByUser"] = flag(cost.isEditedByUser)
    }

    private static func fixedCost(id: String, _ reader: SyncFieldReader) throws -> FixedCost {
        let prices = try JSONDecoder().decode([FixedCost.Price].self, from: Data(try reader.text("prices").utf8))
        var cost = FixedCost(
            id: id,
            categoryId: try reader.text("categoryId"),
            memo: try reader.text("memo"),
            asksForAmount: try reader.flag("asksForAmount"),
            prices: prices,
            dayOfMonth: try reader.number("dayOfMonth"),
            start: try reader.day("start"),
            end: try reader.optionalDay("end"),
            paidBy: reader.optionalText("paidBy"),
            movesWeekendToMonday: try reader.flag("movesWeekendToMonday"),
            createsAfter: try reader.optionalDay("createsAfter"),
            archivedAt: reader.optionalDate("archivedAt")
        )
        cost.isEditedByUser = try reader.flag("isEditedByUser")
        return cost
    }

    private static func flag(_ value: Bool) -> SyncValue {
        .number(value ? 1 : 0)
    }

    private static func date(_ value: Date) -> SyncValue {
        .milliseconds(Int64((value.timeIntervalSince1970 * 1000).rounded()))
    }
}
