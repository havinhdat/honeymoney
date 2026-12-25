import Foundation

nonisolated struct Expense: Identifiable, Codable, Hashable, Sendable {
    let id: String
    var amountVND: Int
    var day: Day
    var categoryId: String
    var memo: String
    var paidBy: String?
    var enteredBy: String?
    var isMajor: Bool
    var isMajorChosenByUser: Bool
    var original: OriginalAmount?
    var fixedCostId: String?
    let createdAt: Date
    var updatedAt: Date
    var updatedBy: String?
    var deletedAt: Date?

    init(
        id: String = UUID().uuidString,
        amountVND: Int,
        day: Day,
        categoryId: String,
        memo: String = "",
        paidBy: String? = nil,
        enteredBy: String? = nil,
        isMajor: Bool = false,
        isMajorChosenByUser: Bool = false,
        original: OriginalAmount? = nil,
        fixedCostId: String? = nil,
        createdAt: Date,
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.amountVND = amountVND
        self.day = day
        self.categoryId = categoryId
        self.memo = memo
        self.paidBy = paidBy
        self.enteredBy = enteredBy
        self.isMajor = isMajor
        self.isMajorChosenByUser = isMajorChosenByUser
        self.original = original
        self.fixedCostId = fixedCostId
        self.createdAt = createdAt
        self.updatedAt = createdAt
        self.updatedBy = enteredBy
        self.deletedAt = deletedAt
    }

    var isUntouched: Bool {
        updatedBy == nil || updatedAt == createdAt
    }

    mutating func applyMajorLimit(_ limit: Int) {
        guard !isMajorChosenByUser else { return }
        isMajor = fixedCostId == nil && amountVND >= limit
    }

    mutating func chooseMajor(_ value: Bool) {
        isMajor = value
        isMajorChosenByUser = true
    }
}
