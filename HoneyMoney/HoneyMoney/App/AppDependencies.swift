import Foundation

enum AppDependencies {
    static let inMemoryArgument = "-in-memory"
    static let sampleArgument = "-sample-data"

    static func makeStore(arguments: [String]) -> LedgerStore {
        if arguments.contains(inMemoryArgument) {
            return LedgerStore(repository: InMemoryLedgerRepository(), rates: FixedRateSource())
        }
        if arguments.contains(sampleArgument) { return .preview }
        let directory = URL.applicationSupportDirectory.appending(path: "HoneyMoney")
        return LedgerStore(
            repository: LocalLedgerRepository(directory: directory),
            rates: CachedRateSource(source: FrankfurterRateSource(), fileURL: directory.appending(path: "rates.json")),
            defaults: .standard
        )
    }
}
