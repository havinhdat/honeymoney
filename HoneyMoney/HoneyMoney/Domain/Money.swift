import Foundation

nonisolated enum Money {
    static let vnd = "VND"
    static let maximumVND = 1_000_000_000_000

    static func parse(_ text: String) -> Decimal? {
        let normalized = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard normalized.contains(where: \.isNumber),
              normalized.allSatisfy({ $0.isASCII && ($0.isNumber || $0 == ".") }),
              normalized.count(where: { $0 == "." }) <= 1
        else { return nil }
        return Decimal(string: normalized, locale: Locale(identifier: "en_US_POSIX"))
    }

    static func vndFromThousands(_ text: String) -> Int? {
        guard let value = parse(text) else { return nil }
        let amount = value * 1000
        guard amount == rounded(amount) else { return nil }
        return validVND(amount)
    }

    static func thousandsText(fromVND amount: Int, locale: Locale) -> String {
        (Decimal(amount) / 1000).formatted(.number.grouping(.never).precision(.fractionLength(0...3)).locale(locale))
    }

    static func convertToVND(_ amount: Decimal, rate: Decimal) -> Int? {
        guard amount >= 0, rate > 0 else { return nil }
        return validVND(rounded(amount * rate))
    }

    private static func validVND(_ amount: Decimal) -> Int? {
        guard amount >= 0, amount <= Decimal(maximumVND) else { return nil }
        return NSDecimalNumber(decimal: amount).intValue
    }

    private static func rounded(_ amount: Decimal) -> Decimal {
        var source = amount
        var result = Decimal()
        NSDecimalRound(&result, &source, 0, .plain)
        return result
    }
}
