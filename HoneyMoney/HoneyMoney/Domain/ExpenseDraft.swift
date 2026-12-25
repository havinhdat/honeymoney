import Foundation

nonisolated struct ExpenseDraft: Hashable, Sendable {
    var amountText = ""
    var currency = Money.vnd {
        didSet {
            guard currency != oldValue else { return }
            rate = nil
            rateRequestDay = nil
            hasTypedRate = false
        }
    }
    var rate: ExchangeRate?
    var rateRequestDay: Day?
    var hasTypedRate = false
    var day: Day
    var paidBy: String?
    var memo = ""
    var majorChoice: Bool?

    init(day: Day, currency: String = Money.vnd, paidBy: String?) {
        self.day = day
        self.currency = currency
        self.paidBy = paidBy
    }

    init(_ expense: Expense, locale: Locale) {
        day = expense.day
        paidBy = expense.paidBy
        memo = expense.memo
        majorChoice = expense.isMajorChosenByUser ? expense.isMajor : nil
        if let original = expense.original {
            currency = original.currency
            amountText = original.amount.formatted(.number.grouping(.never).precision(.fractionLength(0...8)).locale(locale))
            rate = ExchangeRate(currency: original.currency, rate: original.rate, day: original.rateDay)
            hasTypedRate = true
        } else {
            amountText = Money.thousandsText(fromVND: expense.amountVND, locale: locale)
        }
    }

    var isForeign: Bool {
        currency != Money.vnd
    }

    var amountVND: Int? {
        guard isForeign else { return Money.vndFromThousands(amountText) }
        guard let amount = Money.parse(amountText), let rate, rate.currency == currency else { return nil }
        return Money.convertToVND(amount, rate: rate.rate)
    }

    var original: OriginalAmount? {
        guard isForeign, let amount = Money.parse(amountText), let rate, rate.currency == currency else { return nil }
        return OriginalAmount(amount: amount, currency: currency, rate: rate.rate, rateDay: rate.day)
    }

    mutating func forgetTypedRate() {
        guard hasTypedRate else { return }
        rate = nil
        rateRequestDay = nil
        hasTypedRate = false
    }

    var hasCurrentRate: Bool {
        !needsRate && (hasTypedRate || rateRequestDay == day)
    }

    var needsRate: Bool {
        isForeign && rate?.currency != currency
    }
}
