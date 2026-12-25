import Foundation

extension Int {
    var vndText: String {
        formatted(.currency(code: Money.vnd))
    }

    var compactVNDText: String {
        formatted(.number.notation(.compactName).precision(.significantDigits(1...3)))
    }
}

extension Decimal {
    func currencyText(_ code: String) -> String {
        formatted(.currency(code: code))
    }
}

extension Day {
    var date: Date {
        date(in: .localGregorian)
    }

    func title(today: Day) -> String {
        if self == today { return String(localized: "Today") }
        if self == today.adding(days: -1) { return String(localized: "Yesterday") }
        let base = Date.FormatStyle().weekday(.abbreviated).day().month(.abbreviated)
        return date.formatted(year == today.year ? base : base.year())
    }
}

extension YearMonth {
    var title: String {
        firstDay.date.formatted(.dateTime.month(.wide).year())
    }
}
