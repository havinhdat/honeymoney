import Foundation

nonisolated struct ExchangeRate: Hashable, Sendable {
    let currency: String
    let rate: Decimal
    let day: Day
}

extension ExchangeRate: Codable {
    private enum CodingKeys: String, CodingKey {
        case currency, rate, day
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            currency: try container.decode(String.self, forKey: .currency),
            rate: try container.decodeDecimalText(forKey: .rate),
            day: try container.decode(Day.self, forKey: .day)
        )
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(currency, forKey: .currency)
        try container.encode(rate.plainText, forKey: .rate)
        try container.encode(day, forKey: .day)
    }
}

nonisolated protocol RateSource: Sendable {
    func rate(for currency: String, on day: Day) async throws -> ExchangeRate
}

nonisolated enum RateError: Error, Equatable {
    case unavailable
}
