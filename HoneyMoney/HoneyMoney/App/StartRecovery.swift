import Foundation
import Observation

@Observable
final class StartRecovery {
    enum Offer {
        case household(FoundHousehold)
        case backup(FoundBackup)
        case person
    }

    var offer: Offer?

    private static let startedKey = "hasStarted"

    @ObservationIgnored private let defaults: UserDefaults?
    @ObservationIgnored private var isChecking = false
    private(set) var hasStarted: Bool {
        didSet { defaults?.set(hasStarted, forKey: Self.startedKey) }
    }

    init(defaults: UserDefaults? = nil) {
        self.defaults = defaults
        hasStarted = defaults?.bool(forKey: Self.startedKey) ?? false
    }

    func check(_ store: LedgerStore) async {
        guard !hasStarted, !isChecking, offer == nil else { return }
        guard !(store.sync?.isOn ?? false) else {
            hasStarted = true
            return
        }
        isChecking = true
        defer { isChecking = false }
        do {
            if let household = try await store.sync?.cloud.findHousehold() {
                guard !(store.sync?.isOn ?? false) else { return }
                offer = .household(household)
                return
            }
            if let backup = try await store.backup?.latest() {
                offer = .backup(backup)
                return
            }
            hasStarted = !store.ledger.expenses.isEmpty
        } catch {
            hasStarted = false
        }
    }

    func finish() {
        hasStarted = true
    }

    func use(_ household: FoundHousehold, in store: LedgerStore) async {
        guard let sync = store.sync, await sync.connect(household, store) else { return }
        finish()
    }

    func use(_ backup: FoundBackup, in store: LedgerStore) async {
        guard await store.restoreKeepingNewItems(backup.ledger) else { return }
        finish()
        if !store.needsNames { offer = .person }
    }
}
