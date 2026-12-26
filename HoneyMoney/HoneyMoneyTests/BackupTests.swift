import Foundation
import Testing
@testable import HoneyMoney

struct BackupTests {
    private final class Clock {
        var day = TestData.day("2026-12-26")
    }

    private let clock = Clock()
    private let root = URL.temporaryDirectory.appending(path: UUID().uuidString)
    private let defaults = UserDefaults(suiteName: UUID().uuidString)

    private let sample = {
        var ledger = Ledger.initial
        ledger.expenses = [TestData.expense(82_500, on: "2026-12-25")]
        return ledger
    }()

    private func names() throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: root.path).sorted()
    }

    private func write(_ name: String, _ text: String = "{}") throws {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try Data(text.utf8).write(to: root.appending(path: name))
    }

    private func makeBackup(upload: @escaping @Sendable (URL) throws -> BackupUpload = { _ in .done }) -> AutomaticBackup {
        let root = root
        return AutomaticBackup(folder: BackupFolder(phone: "A1B2", locate: { root }, upload: upload), defaults: defaults)
    }

    private func makeStore(_ ledger: Ledger, backup: AutomaticBackup) async -> LedgerStore {
        let clock = clock
        let store = LedgerStore(
            repository: InMemoryLedgerRepository(ledger: ledger),
            rates: FixedRateSource(),
            backup: backup,
            calendar: .utcGregorian,
            now: { clock.day.date(in: .utcGregorian) }
        )
        await store.load()
        return store
    }

    @Test func keepsSevenDaysAndTheLastBackupOfTwelveMonths() {
        let last = TestData.day("2026-12-26")
        let days = Set((0..<500).map { last.adding(days: -$0) })
        let kept = days.subtracting(BackupRetention.expired(days)).sorted(by: >).map(\.text)
        #expect(kept == [
            "2026-12-26", "2026-12-25", "2026-12-24", "2026-12-23", "2026-12-22", "2026-12-21", "2026-12-20",
            "2026-11-30", "2026-10-31", "2026-09-30", "2026-08-31", "2026-07-31", "2026-06-30",
            "2026-05-31", "2026-04-30", "2026-03-31", "2026-02-28", "2026-01-31"
        ])
    }

    @Test func dailyDeletesNeverRemoveTheEndOfAMonth() {
        var saved: Set<Day> = []
        for offset in 0..<400 {
            saved.insert(TestData.day("2025-11-22").adding(days: offset))
            saved.subtract(BackupRetention.expired(saved))
        }
        #expect(saved.max() == TestData.day("2026-12-26"))
        #expect(saved.count == 18)
        #expect(saved.contains(TestData.day("2026-01-31")))
    }

    @Test func backupRestoresTheSameData() async throws {
        let backup = makeBackup()
        await backup.backUpIfDue(sample, on: clock.day)
        #expect(try names() == ["Automatic backup 2026-12-26 A1B2.json"])
        let data = try await ImportedFile.read(root.appending(path: "Automatic backup 2026-12-26 A1B2.json"))
        #expect(try LedgerCoding.decode(data) == sample)
        #expect(backup.status.lastDay == clock.day)
        #expect(backup.problem == nil)
    }

    @Test func unchangedDataMakesNoSecondBackup() async throws {
        await makeBackup().backUpIfDue(sample, on: clock.day)
        await makeBackup().backUpIfDue(sample, on: clock.day.adding(days: 1))
        #expect(try names().count == 1)
        var changed = sample
        changed.expenses.append(TestData.expense(5_000, on: "2026-12-26"))
        await makeBackup().backUpIfDue(changed, on: clock.day.adding(days: 1))
        #expect(try names().count == 2)
    }

    @Test func deletedBackupsAreMadeAgain() async throws {
        let backup = makeBackup()
        await backup.backUpIfDue(sample, on: clock.day)
        try FileManager.default.removeItem(at: root)
        await backup.backUpIfDue(sample, on: clock.day)
        #expect(try names().count == 1)
    }

    @Test func automaticBackupNeverReplacesTheBackupOfToday() async throws {
        try write("Automatic backup 2026-12-26 A1B2.json", "older")
        await makeBackup().backUpIfDue(sample, on: clock.day)
        #expect(try Data(contentsOf: root.appending(path: "Automatic backup 2026-12-26 A1B2.json")) == Data("older".utf8))
    }

    @Test func backUpNowReplacesTheBackupOfToday() async throws {
        let backup = makeBackup()
        await backup.backUpIfDue(sample, on: clock.day)
        var changed = sample
        changed.expenses.append(TestData.expense(5_000, on: "2026-12-26"))
        await backup.backUpNow(changed, on: clock.day)
        #expect(try names().count == 1)
        #expect(try LedgerCoding.decode(Data(contentsOf: root.appending(path: "Automatic backup 2026-12-26 A1B2.json"))) == changed)
    }

    @Test func deletesOnlyItsOwnFiles() async throws {
        let others = ["Honey Money backup 2020-01-01 A1B2.json", "Automatic backup 2020-01-01 2.json", "Automatic backup 2020-1-1 A1B2.json", "Automatic backup 2020-01-01 C3D4.json", "notes.txt"]
        for name in others { try write(name) }
        for month in 1...12 { try write("Automatic backup 2025-\(month < 10 ? "0" : "")\(month)-01 A1B2.json") }
        try write("Automatic backup 2020-01-01 A1B2.json")
        try write(".Automatic backup 2020-02-01 A1B2.json.icloud")
        await makeBackup().backUpIfDue(sample, on: clock.day)
        let left = try names()
        #expect(others.allSatisfy(left.contains))
        #expect(!left.contains("Automatic backup 2020-01-01 A1B2.json"))
        #expect(!left.contains(".Automatic backup 2020-02-01 A1B2.json.icloud"))
        #expect(!left.contains("Automatic backup 2025-01-01 A1B2.json"))
        #expect(left.contains("Automatic backup 2025-02-01 A1B2.json"))
    }

    @Test func missingDriveIsShown() async {
        let backup = AutomaticBackup(folder: BackupFolder(phone: "A1B2", locate: { nil }))
        await backup.backUpIfDue(sample, on: clock.day)
        #expect(backup.problem == .noDrive)
        backup.isOn = false
        #expect(backup.problem == nil)
        await backup.refresh()
        #expect(backup.problem == nil)
    }

    @Test func failedBackupStaysVisibleUntilOneWorks() async throws {
        try write("Automatic backup 2026-12-20 A1B2.json")
        let backup = makeBackup()
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: root.path)
        await backup.backUpIfDue(sample, on: clock.day)
        #expect(backup.problem == .notSaved)
        await backup.refresh()
        #expect(backup.problem == .notSaved)
        #expect(backup.status.lastDay == TestData.day("2026-12-20"))
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: root.path)
        await backup.backUpIfDue(sample, on: clock.day)
        #expect(backup.problem == nil)
        #expect(backup.status.lastDay == clock.day)
    }

    @Test func fullStorageIsShown() async {
        let backup = makeBackup(upload: { _ in .storageFull })
        await backup.backUpIfDue(sample, on: clock.day)
        #expect(backup.problem == .storageFull)
    }

    @Test func offStaysOffAfterARestart() async {
        makeBackup().isOn = false
        let backup = makeBackup()
        #expect(!backup.isOn)
        await backup.backUpIfDue(sample, on: clock.day)
        #expect(!FileManager.default.fileExists(atPath: root.path))
    }

    @Test func emptyAppMakesNoBackup() async {
        let store = await makeStore(.initial, backup: makeBackup())
        await store.backUpIfDue()
        await store.backUpNow()
        #expect(!FileManager.default.fileExists(atPath: root.path))
    }

    @Test func storeMakesOneBackupADayAfterAChange() async throws {
        let store = await makeStore(sample, backup: makeBackup())
        await store.backUpIfDue()
        clock.day = clock.day.adding(days: 1)
        await store.refreshDay()
        await store.backUpIfDue()
        #expect(try names().count == 1)
        await store.setMajorLimit(1)
        await store.backUpIfDue()
        #expect(try names().count == 2)
    }
}
