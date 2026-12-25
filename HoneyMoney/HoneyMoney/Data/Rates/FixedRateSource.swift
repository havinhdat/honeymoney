import Foundation

nonisolated struct FixedRateSource: RateSource {
    var rate: Decimal = 160

    func rate(for currency: String, on day: Day) async throws -> ExchangeRate {
        ExchangeRate(currency: currency, rate: rate, day: day)
    }
}
