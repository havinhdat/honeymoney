import Foundation
import Observation

@Observable
final class HouseholdSync {
    enum Failure: Equatable {
        case noAccount, notReachable, ownInvitation, invitationClosed, notSaved, noSharedData
    }

    private(set) var summary = SyncSummary()
    private(set) var isWorking = false
    var failure: Failure?
    var invitation: HouseholdInvitation?

    let cloud: any HouseholdCloud

    @ObservationIgnored private let repository: LocalLedgerRepository
    @ObservationIgnored private var following: Task<Void, Never>?

    init(repository: LocalLedgerRepository, cloud: any HouseholdCloud) {
        self.repository = repository
        self.cloud = cloud
    }

    var isOn: Bool {
        summary.role != nil
    }

    func readSummary() async {
        guard let latest = try? await repository.summary else { return }
        summary = latest
    }

    func follow(_ store: LedgerStore) {
        guard following == nil else { return }
        let updates = repository.updates
        following = Task { [weak self, weak store] in
            await self?.refresh(store)
            await self?.cloud.start()
            for await _ in updates {
                guard let store else { return }
                await self?.refresh(store)
            }
        }
    }

    func sendSoon() {
        guard isOn else { return }
        Task { await cloud.sendSoon() }
    }

    func syncNow() async {
        guard isOn else { return }
        await cloud.syncNow()
    }

    func connect(_ household: FoundHousehold, _ store: LedgerStore) async -> Bool {
        await work { try await start(household, store) }
    }

    func findSharedData(_ store: LedgerStore) async {
        await work {
            guard let household = try await cloud.findHousehold() else {
                failure = .noSharedData
                return
            }
            try await start(household, store)
        }
    }

    func resetToShared() async {
        await work {
            guard let household = try await cloud.findHousehold() else {
                failure = .noSharedData
                return
            }
            await cloud.stop(leaving: false)
            do {
                try await repository.resetToShared(household)
            } catch {
                await cloud.start()
                throw error
            }
            await cloud.start()
            await cloud.syncNow()
        }
    }

    private func start(_ household: FoundHousehold, _ store: LedgerStore) async throws {
        let person = household.personId(in: store.people)
        try await repository.connect(to: household, as: person, insteadOf: store.ownerId)
        if let person { store.ownerId = person }
        await cloud.start()
        await cloud.syncNow()
    }

    func invite(_ store: LedgerStore) async {
        await work {
            if !isOn, let household = try await cloud.findHousehold() {
                try await start(household, store)
                guard household.role == .owner else { return }
                invitation = try await cloud.invite()
                return
            }
            let created = try await cloud.invite()
            if !isOn {
                try await repository.startAsOwner(personId: store.ownerId)
                await cloud.start()
            }
            invitation = created
        }
    }

    func join(_ request: JoinRequest) async {
        await work {
            let zoneOwner = try await cloud.accept(request)
            await cloud.stop(leaving: false)
            try await repository.startAsPartner(zoneOwner: zoneOwner)
            await cloud.start()
            await cloud.syncNow()
        }
    }

    func stop() async {
        await work {
            if summary.role == .owner { try await cloud.endShare() }
            await cloud.stop(leaving: true)
            try await repository.stopSync()
        }
    }

    private func refresh(_ store: LedgerStore?) async {
        guard let latest = try? await repository.summary else { return }
        let hadAllData = summary.hasAllData
        summary = latest
        await store?.showReceivedChanges(startsMissingCosts: !hadAllData && latest.hasAllData)
        guard latest.needsPerson, let store, let owner = latest.householdOwnerId,
              let partner = store.people.first(where: { $0.id != owner })
        else { return }
        store.ownerId = partner.id
        try? await repository.finishChoosingPerson()
    }

    @discardableResult
    private func work(_ body: () async throws -> Void) async -> Bool {
        guard !isWorking else { return false }
        isWorking = true
        defer { isWorking = false }
        do {
            try await body()
            return true
        } catch let error as HouseholdCloudError {
            failure = switch error {
            case .noAccount: .noAccount
            case .ownInvitation: .ownInvitation
            case .noInvitation: .invitationClosed
            case .notReachable: .notReachable
            }
        } catch is LedgerError {
            failure = .notSaved
        } catch {
            failure = .notReachable
        }
        return false
    }
}
