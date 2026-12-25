import Foundation

actor CachedRateSource: RateSource {
    private let source: any RateSource
    private let fileURL: URL?
    private var requested: [String: ExchangeRate] = [:]
    private var latest: [String: ExchangeRate]?

    init(source: any RateSource, fileURL: URL?) {
        self.source = source
        self.fileURL = fileURL
    }

    func rate(for currency: String, on day: Day) async throws -> ExchangeRate {
        let key = currency + day.text
        if let known = requested[key] { return known }
        do {
            let fresh = try await source.rate(for: currency, on: day)
            requested[key] = fresh
            remember(fresh)
            return fresh
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            guard !Task.isCancelled else { throw CancellationError() }
            guard let saved = saved()[currency] else { throw RateError.unavailable }
            return saved
        }
    }

    private func saved() -> [String: ExchangeRate] {
        if let latest { return latest }
        let stored = fileURL
            .flatMap { try? Data(contentsOf: $0) }
            .flatMap { try? JSONDecoder().decode([String: ExchangeRate].self, from: $0) } ?? [:]
        latest = stored
        return stored
    }

    private func remember(_ rate: ExchangeRate) {
        var rates = saved()
        if let known = rates[rate.currency], known.day > rate.day { return }
        rates[rate.currency] = rate
        latest = rates
        guard let fileURL, let data = try? JSONEncoder().encode(rates) else { return }
        try? FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: fileURL, options: .atomic)
    }
}
