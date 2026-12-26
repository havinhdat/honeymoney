import Foundation

enum AppDependencies {
    static let inMemoryArgument = "-in-memory"
    static let sampleArgument = "-sample-data"
    static let simulatedCloudArgument = "-simulated-cloud"

    static func makeStore(arguments: [String]) -> LedgerStore {
        if arguments.contains(inMemoryArgument) {
            return LedgerStore(repository: InMemoryLedgerRepository(), rates: FixedRateSource())
        }
        if arguments.contains(sampleArgument) { return .preview }
        #if DEBUG
        if let store = simulatedStore(arguments: arguments) { return store }
        #endif
        let directory = URL.applicationSupportDirectory.appending(path: "HoneyMoney")
        let repository = LocalLedgerRepository(directory: directory)
        return LedgerStore(
            repository: repository,
            rates: CachedRateSource(source: FrankfurterRateSource(), fileURL: directory.appending(path: "rates.json")),
            sync: CloudSettings.isEnabled ? HouseholdSync(repository: repository, cloud: CloudKitCloud(repository: repository)) : nil,
            defaults: .standard
        )
    }

    #if DEBUG
    private static func simulatedStore(arguments: [String]) -> LedgerStore? {
        guard let position = arguments.firstIndex(of: simulatedCloudArgument), arguments.indices.contains(position + 1) else { return nil }
        let server = SimulatedServer(directory: URL(filePath: arguments[position + 1]))
        let repository = LocalLedgerRepository(directory: .applicationSupportDirectory.appending(path: "HoneyMoneySimulated"))
        return LedgerStore(
            repository: repository,
            rates: FixedRateSource(),
            sync: HouseholdSync(repository: repository, cloud: SimulatedCloud(server: server, repository: repository)),
            defaults: UserDefaults(suiteName: "simulated")
        )
    }
    #endif
}
