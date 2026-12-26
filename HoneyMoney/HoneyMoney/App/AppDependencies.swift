import UIKit

enum AppDependencies {
    static let inMemoryArgument = "-in-memory"
    static let sampleArgument = "-sample-data"
    static let simulatedCloudArgument = "-simulated-cloud"
    static let simulatedAccountArgument = "-simulated-account"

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
            backup: CloudSettings.isEnabled ? AutomaticBackup(folder: .iCloudDrive(containerId: CloudSettings.containerId, phone: phone), defaults: .standard) : nil,
            recovery: CloudSettings.isEnabled ? StartRecovery(defaults: .standard) : nil,
            defaults: .standard
        )
    }

    private static var phone: String {
        String(UIDevice.current.identifierForVendor?.uuidString.prefix(BackupFolder.phoneLength) ?? "0000")
    }

    #if DEBUG
    private static func simulatedStore(arguments: [String]) -> LedgerStore? {
        guard let position = arguments.firstIndex(of: simulatedCloudArgument), arguments.indices.contains(position + 1) else { return nil }
        let server = SimulatedServer(directory: URL(filePath: arguments[position + 1]))
        let directory = URL.applicationSupportDirectory.appending(path: "HoneyMoneySimulated")
        let backups = directory.appending(path: "Backups")
        let defaults = UserDefaults(suiteName: "simulated")
        let account = arguments.firstIndex(of: simulatedAccountArgument)
            .flatMap { arguments.indices.contains($0 + 1) ? SyncRole(rawValue: arguments[$0 + 1]) : nil }
        let repository = LocalLedgerRepository(directory: directory)
        return LedgerStore(
            repository: repository,
            rates: FixedRateSource(),
            sync: HouseholdSync(repository: repository, cloud: SimulatedCloud(server: server, repository: repository, account: account)),
            backup: AutomaticBackup(folder: BackupFolder(phone: phone, locate: { backups }), defaults: defaults),
            recovery: StartRecovery(defaults: defaults),
            defaults: defaults
        )
    }
    #endif
}
