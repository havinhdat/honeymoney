import Foundation

nonisolated struct OriginalAmount: Hashable, Sendable {
    let amount: Decimal
    let currency: String
    let rate: Decimal
    let rateDay: Day
}

extension OriginalAmount: Codable {
    private enum CodingKeys: String, CodingKey {
        case amount, currency, rate, rateDay
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            amount: try container.decodeDecimalText(forKey: .amount),
            currency: try container.decode(String.self, forKey: .currency),
            rate: try container.decodeDecimalText(forKey: .rate),
            rateDay: try container.decode(Day.self, forKey: .rateDay)
        )
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(amount.plainText, forKey: .amount)
        try container.encode(currency, forKey: .currency)
        try container.encode(rate.plainText, forKey: .rate)
        try container.encode(rateDay, forKey: .rateDay)
    }
}

nonisolated extension Decimal {
    var plainText: String {
        NSDecimalNumber(decimal: self).description(withLocale: Locale(identifier: "en_US_POSIX"))
    }
}

nonisolated extension KeyedDecodingContainer {
    func decodeDecimalText(forKey key: Key) throws -> Decimal {
        let text = try decode(String.self, forKey: key)
        guard let value = Decimal(string: text, locale: Locale(identifier: "en_US_POSIX")) else {
            throw DecodingError.dataCorruptedError(forKey: key, in: self, debugDescription: "Invalid number")
        }
        return value
    }
}
