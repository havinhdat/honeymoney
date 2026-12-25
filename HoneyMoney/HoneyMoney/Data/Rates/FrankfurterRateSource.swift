import Foundation

nonisolated struct FrankfurterRateSource: RateSource {
    private struct Entry: Decodable {
        let date: Day
        let base: String
        let quote: String
        let rate: Decimal
    }

    private let session: URLSession

    init(session: URLSession = FrankfurterRateSource.makeSession()) {
        self.session = session
    }

    func rate(for currency: String, on day: Day) async throws -> ExchangeRate {
        guard let url = Self.url(currency: currency, day: day) else { throw RateError.unavailable }
        let (data, response) = try await session.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw RateError.unavailable }
        return try Self.decode(data, currency: currency)
    }

    static func url(currency: String, day: Day) -> URL? {
        var components = URLComponents(string: "https://api.frankfurter.dev/v2/rates")
        components?.queryItems = [
            URLQueryItem(name: "base", value: currency),
            URLQueryItem(name: "quotes", value: Money.vnd),
            URLQueryItem(name: "date", value: day.text)
        ]
        return components?.url
    }

    static func decode(_ data: Data, currency: String) throws -> ExchangeRate {
        let entries = try JSONDecoder().decode([Entry].self, from: data)
        guard let entry = entries.first(where: { $0.base == currency && $0.quote == Money.vnd }), entry.rate > 0 else {
            throw RateError.unavailable
        }
        return ExchangeRate(currency: currency, rate: entry.rate, day: entry.date)
    }

    static func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 8
        return URLSession(configuration: configuration)
    }
}
