import Foundation
import Testing
@testable import HoneyMoney

struct StartRecoveryTests {
    private nonisolated static let date = Day(year: 2026, month: 12, day: 26).date(in: .utcGregorian)

    private final class Phone {
        let repository: LocalLedgerRepository
        let cloud: SimulatedCloud
        let sync: HouseholdSync
        let recovery = StartRecovery()
        let store: LedgerStore

        init(_ root: URL, account: SyncRole, name: String) {
            repository = LocalLedgerRepository(directory: root.appending(path: name), now: { StartRecoveryTests.date })
            let server = SimulatedServer(directory: root.appending(path: "server"))
            cloud = SimulatedCloud(server: server, repository: repository, pollInterval: nil, account: account)
            sync = HouseholdSync(repository: repository, cloud: cloud)
            let backups = root.appending(path: "backups-\(account.rawValue)")
            store = LedgerStore(
                repository: repository,
                rates: FixedRateSource(),
                sync: sync,
                backup: AutomaticBackup(folder: BackupFolder(phone: name, locate: { backups })),
                recovery: recovery,
                calendar: .utcGregorian,
                now: { StartRecoveryTests.date }
            )
        }

        @discardableResult
        func add(_ text: String) async -> Expense? {
            var draft = ExpenseDraft(day: store.today, paidBy: store.ownerId)
            draft.amountText = text
            return await store.add(draft, categoryId: "lunch")
        }

        func open() async {
            await store.load()
            await store.backUpIfDue()
        }

        func acceptOffer() async throws {
            let offer = try #require(recovery.offer)
            recovery.offer = nil
            switch offer {
            case .household(let household): await recovery.use(household, in: store)
            case .backup(let backup): await recovery.use(backup, in: store)
            case .person: Issue.record("No data was offered")
            }
        }

        func waitUntil(_ condition: () -> Bool) async {
            for _ in 0..<10_000 where !condition() { await Task.yield() }
        }
    }

    private let root = URL.temporaryDirectory.appending(path: UUID().uuidString)

    private func startHousehold() async throws -> (Phone, Phone) {
        let owner = Phone(root, account: .owner, name: "OLD1")
        let partner = Phone(root, account: .partner, name: "OLD2")
        await owner.open()
        await partner.open()
        await owner.store.put(Person(id: Person.first.id, name: "An"))
        await owner.store.put(Person(id: Person.second.id, name: "Binh"))
        await owner.store.setMajorLimit(20_000_000)
        var lunch = try #require(owner.store.category("lunch"))
        lunch.name = "Noon"
        await owner.store.put(lunch)
        await owner.add("85")
        await owner.sync.invite(owner.store)
        await owner.cloud.syncNow()
        await partner.sync.join(.simulated)
        await partner.waitUntil { partner.store.ownerId == Person.second.id && partner.sync.isOn }
        await owner.waitUntil { owner.sync.isOn }
        return (owner, partner)
    }

    @Test func newOwnerPhoneKeepsTheSharedDataAndNewExpenses() async throws {
        let (_, partner) = try await startHousehold()
        let phone = Phone(root, account: .owner, name: "NEW1")
        await phone.store.load()
        await phone.add("40")
        await phone.store.backUpIfDue()
        try await phone.acceptOffer()
        await phone.waitUntil { phone.store.expenses.count == 2 }
        #expect(phone.sync.summary.role == .owner)
        #expect(phone.store.ownerId == Person.first.id)
        #expect(phone.store.category("lunch")?.name == "Noon")
        #expect(phone.store.ledger.majorLimit == 20_000_000)
        #expect(phone.store.personName(Person.first.id) == "An")
        await partner.cloud.syncNow()
        await partner.waitUntil { partner.store.expenses.count == 2 }
        #expect(partner.store.expenses.count == 2)
        #expect(partner.store.category("lunch")?.name == "Noon")
        #expect(partner.store.ledger.majorLimit == 20_000_000)
        #expect(phone.recovery.hasStarted)
    }

    @Test func inviteFromANewPhoneDoesNotSendTheDefaults() async throws {
        let (_, partner) = try await startHousehold()
        let phone = Phone(root, account: .owner, name: "NEW1")
        await phone.store.load()
        await phone.sync.invite(phone.store)
        await phone.cloud.syncNow()
        await partner.cloud.syncNow()
        await phone.waitUntil { phone.store.expenses.count == 1 }
        #expect(phone.store.category("lunch")?.name == "Noon")
        #expect(try await partner.repository.load().majorLimit == 20_000_000)
        #expect(try await partner.repository.load().categories.first { $0.id == "lunch" }?.name == "Noon")
        #expect(phone.sync.invitation != nil)
    }

    @Test func newPartnerPhoneBelongsToThePartner() async throws {
        _ = try await startHousehold()
        let phone = Phone(root, account: .partner, name: "NEW2")
        await phone.store.load()
        let added = try #require(await phone.add("40"))
        await phone.store.backUpIfDue()
        try await phone.acceptOffer()
        await phone.waitUntil { phone.store.expenses.count == 2 }
        #expect(phone.store.ownerId == Person.second.id)
        let expense = try #require(phone.store.expenses.first { $0.id == added.id })
        #expect(expense.paidBy == Person.second.id)
        #expect(expense.enteredBy == Person.second.id)
        #expect(phone.store.expenses.first { $0.id != added.id }?.paidBy == Person.first.id)
    }

    @Test func offlinePhoneChecksAgainAndMakesNoBackupBefore() async throws {
        _ = try await startHousehold()
        let phone = Phone(root, account: .owner, name: "NEW1")
        await phone.cloud.setOffline(true)
        await phone.store.load()
        await phone.add("40")
        await phone.store.backUpIfDue()
        #expect(phone.recovery.offer == nil)
        #expect(!phone.recovery.hasStarted)
        #expect(phone.store.backup?.status.lastDay == nil)
        await phone.sync.invite(phone.store)
        #expect(phone.sync.failure == .notReachable)
        #expect(!phone.sync.isOn)
        await phone.cloud.setOffline(false)
        await phone.store.backUpIfDue()
        guard case .household = phone.recovery.offer else {
            Issue.record("No shared data was offered")
            return
        }
    }

    @Test func newPhoneWithoutSharingRestoresTheLatestBackup() async throws {
        let old = Phone(root, account: .owner, name: "OLD1")
        await old.store.load()
        await old.store.put(Person(id: Person.first.id, name: "An"))
        await old.store.put(Person(id: Person.second.id, name: "Binh"))
        await old.add("85")
        await old.store.backUpIfDue()
        let phone = Phone(root, account: .owner, name: "NEW1")
        await phone.store.load()
        await phone.add("40")
        await phone.store.backUpIfDue()
        #expect(phone.store.backup?.status.lastDay == nil)
        try await phone.acceptOffer()
        #expect(phone.store.expenses.count == 2)
        guard case .person = phone.recovery.offer else {
            Issue.record("The person was not asked")
            return
        }
        await phone.store.backUpIfDue()
        let files = try FileManager.default.contentsOfDirectory(atPath: root.appending(path: "backups-owner").path)
        #expect(files.sorted() == ["Automatic backup 2026-12-26 NEW1.json", "Automatic backup 2026-12-26 OLD1.json"])
    }

    @Test func damagedBackupIsSkipped() async throws {
        let folder = root.appending(path: "backups-owner")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("broken".utf8).write(to: folder.appending(path: "Automatic backup 2026-12-25 OLD1.json"))
        var ledger = Ledger.initial
        ledger.expenses = [TestData.expense(5_000, on: "2026-12-20")]
        try LedgerCoding.encode(ledger).write(to: folder.appending(path: "Automatic backup 2026-12-20 OLD1.json"))
        let phone = Phone(root, account: .owner, name: "NEW1")
        await phone.open()
        guard case .backup(let backup) = phone.recovery.offer else {
            Issue.record("No backup was offered")
            return
        }
        #expect(backup.day == TestData.day("2026-12-20"))
    }

    @Test func emptyAccountStartsWithoutAQuestion() async {
        let phone = Phone(root, account: .owner, name: "NEW1")
        await phone.open()
        #expect(phone.recovery.offer == nil)
        #expect(!phone.recovery.hasStarted)
        await phone.add("40")
        await phone.store.backUpIfDue()
        #expect(phone.recovery.hasStarted)
        #expect(phone.store.backup?.status.lastDay == phone.store.today)
    }

    @Test func notNowIsNotAskedAgain() async throws {
        _ = try await startHousehold()
        let phone = Phone(root, account: .owner, name: "NEW1")
        await phone.open()
        phone.recovery.offer = nil
        phone.recovery.finish()
        await phone.store.backUpIfDue()
        #expect(phone.recovery.offer == nil)
        #expect(!phone.sync.isOn)
    }

    @Test func resetWithoutNetworkChangesNothing() async throws {
        let (_, partner) = try await startHousehold()
        await partner.cloud.setOffline(true)
        await partner.add("999")
        await partner.waitUntil { partner.store.expenses.count == 2 }
        await partner.sync.resetToShared()
        #expect(partner.sync.failure == .notReachable)
        #expect(try await partner.repository.load().expenses.count == 2)
        #expect(try await partner.repository.summary.role == .partner)
        #expect(partner.store.ownerId == Person.second.id)
    }

    @Test func resetDropsAnUnsentChange() async throws {
        let (owner, partner) = try await startHousehold()
        await partner.add("999")
        #expect(try await partner.repository.pendingNames.count == 1)
        await partner.sync.resetToShared()
        #expect(partner.sync.failure == nil)
        #expect(try await partner.repository.load().expenses.map(\.amountVND) == [85_000])
        let shared = try await partner.repository.load()
        #expect(shared.categories.first { $0.id == "lunch" }?.name == "Noon")
        #expect(shared.majorLimit == 20_000_000)
        #expect(partner.store.ownerId == Person.second.id)
        await owner.cloud.syncNow()
        #expect(try await owner.repository.load().expenses.count == 1)
    }

    @Test func partnerWhoLeavesCanStartHerOwnHousehold() async throws {
        let (_, partner) = try await startHousehold()
        await partner.sync.stop()
        #expect(try await partner.repository.load().expenses.count == 1)
        try await partner.repository.startAsOwner(personId: partner.store.ownerId)
        #expect(try await partner.repository.summary.role == .owner)
        #expect(try await partner.repository.load().householdOwnerId == Person.second.id)
    }

    @Test func ownerWhoStopsRemovesThePartner() async throws {
        let (owner, partner) = try await startHousehold()
        await owner.sync.stop()
        #expect(try await owner.repository.summary.role == nil)
        await partner.add("40")
        await partner.cloud.syncNow()
        #expect(try await partner.repository.summary.problem == .sharingEnded)
        #expect(try await partner.repository.load().expenses.count == 2)
        #expect(try await owner.repository.load().expenses.count == 1)
        #expect(try await partner.cloud.findHousehold() == nil)
        await owner.waitUntil { !owner.sync.isOn }
        await owner.sync.invite(owner.store)
        await partner.sync.join(.simulated)
        #expect(try await partner.repository.summary.role == .partner)
        #expect(try await partner.repository.load().expenses.count == 1)
    }

    @Test func ownerCannotStopWithoutNetwork() async throws {
        let (owner, _) = try await startHousehold()
        await owner.cloud.setOffline(true)
        await owner.sync.stop()
        #expect(owner.sync.failure == .notReachable)
        #expect(try await owner.repository.summary.role == .owner)
        #expect(try owner.cloud.server.hasPartner)
    }

    @Test func reopenedPhoneMakesNoBackupOfPartOfTheData() async throws {
        let first = Phone(root, account: .partner, name: "NEW2")
        await first.store.load()
        await first.add("40")
        let household = FoundHousehold(role: .partner, zoneOwner: nil, ownerPersonId: Person.first.id)
        try await first.repository.connect(to: household, as: Person.second.id, insteadOf: Person.first.id)
        let reopened = Phone(root, account: .partner, name: "NEW2")
        await reopened.cloud.setOffline(true)
        reopened.recovery.finish()
        await reopened.open()
        #expect(reopened.store.expenses.count == 1)
        #expect(reopened.sync.isOn)
        #expect(!reopened.store.canBackUp)
        #expect(reopened.store.backup?.status.lastDay == nil)
    }

    @Test func missingSharedDataIsReported() async {
        let phone = Phone(root, account: .partner, name: "NEW2")
        await phone.open()
        await phone.sync.findSharedData(phone.store)
        #expect(phone.sync.failure == .noSharedData)
        #expect(!phone.sync.isOn)
    }
}
