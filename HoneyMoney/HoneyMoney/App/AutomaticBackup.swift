import Foundation
import Observation

@Observable
final class AutomaticBackup {
    enum Problem {
        case noDrive, storageFull, notSaved
    }

    private(set) var status = BackupStatus()
    private(set) var problem: Problem?
    private(set) var isWorking = false

    var isOn: Bool {
        didSet {
            defaults?.set(!isOn, forKey: Self.offKey)
            if !isOn { problem = nil }
        }
    }

    private static let offKey = "automaticBackupIsOff"
    private static let digestKey = "lastBackupDigest"

    @ObservationIgnored private let folder: BackupFolder
    @ObservationIgnored private let defaults: UserDefaults?
    @ObservationIgnored private var lastDigest: String? {
        didSet { defaults?.set(lastDigest, forKey: Self.digestKey) }
    }

    init(folder: BackupFolder, defaults: UserDefaults? = nil) {
        self.folder = folder
        self.defaults = defaults
        isOn = !(defaults?.bool(forKey: Self.offKey) ?? false)
        lastDigest = defaults?.string(forKey: Self.digestKey)
    }

    func backUpIfDue(_ ledger: Ledger, on day: Day) async {
        guard isOn else { return }
        await work { lastDigest = try await folder.backUpIfDue(ledger, on: day, lastDigest: lastDigest) }
    }

    func backUpNow(_ ledger: Ledger, on day: Day) async {
        await work { lastDigest = try await folder.backUp(ledger, on: day) }
    }

    func latest() async throws -> FoundBackup? {
        do {
            return try await folder.latest()
        } catch BackupError.noDrive {
            return nil
        }
    }

    func refresh() async {
        let isFailed = problem == .notSaved
        await work {}
        if isFailed, problem == nil, isOn { problem = .notSaved }
    }

    private func work(_ body: () async throws -> Void) async {
        guard !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        var found: Problem?
        do {
            try await body()
            status = try await folder.status()
            found = status.upload == .storageFull ? .storageFull : nil
        } catch BackupError.noDrive {
            status = BackupStatus()
            found = .noDrive
        } catch {
            found = .notSaved
        }
        problem = isOn ? found : nil
    }
}
