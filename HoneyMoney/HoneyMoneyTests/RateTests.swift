import Foundation
import Testing
@testable import HoneyMoney

private actor StubRateSource: RateSource {
    private(set) var calls = 0
    private var isOffline = false

    func rate(for currency: String, on day: Day) async throws -> ExchangeRate {
        calls += 1
        guard !isOffline else { throw RateError.unavailable }
        return ExchangeRate(currency: currency, rate: 160, day: day)
    }

    func goOffline() {
        isOffline = true
    }
}

struct RateTests {
    @Test func readsTheServiceFormatExactly() throws {
        let data = Data(#"[{"date":"2026-11-22","base":"JPY","quote":"VND","rate":162.13}]"#.utf8)
        let rate = try FrankfurterRateSource.decode(data, currency: "JPY")
        #expect(rate == ExchangeRate(currency: "JPY", rate: try #require(Decimal(string: "162.13")), day: TestData.day("2026-11-22")))
        #expect(throws: RateError.unavailable) { try FrankfurterRateSource.decode(Data("[]".utf8), currency: "JPY") }
    }

    @Test func requestHasOnlyCurrencyAndDate() {
        let url = FrankfurterRateSource.url(currency: "JPY", day: TestData.day("2026-12-25"))
        #expect(url?.absoluteString == "https://api.frankfurter.dev/v2/rates?base=JPY&quotes=VND&date=2026-12-25")
    }

    @Test func sameDayIsAskedOnce() async throws {
        let stub = StubRateSource()
        let source = CachedRateSource(source: stub, fileURL: nil)
        _ = try await source.rate(for: "JPY", on: TestData.day("2026-12-25"))
        _ = try await source.rate(for: "JPY", on: TestData.day("2026-12-25"))
        #expect(await stub.calls == 1)
    }

    @Test func offlineUsesTheLastSavedRateAfterRestart() async throws {
        let file = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        let stub = StubRateSource()
        _ = try await CachedRateSource(source: stub, fileURL: file).rate(for: "JPY", on: TestData.day("2026-12-24"))
        await stub.goOffline()
        let restarted = CachedRateSource(source: stub, fileURL: file)
        #expect(try await restarted.rate(for: "JPY", on: TestData.day("2026-12-25")).day == TestData.day("2026-12-24"))
        await #expect(throws: RateError.unavailable) { try await restarted.rate(for: "USD", on: TestData.day("2026-12-25")) }
    }
}
