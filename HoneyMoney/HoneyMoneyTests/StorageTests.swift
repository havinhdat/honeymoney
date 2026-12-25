import Foundation
import Testing
@testable import HoneyMoney

struct StorageTests {
    private func temporaryDirectory() -> URL {
        URL.temporaryDirectory.appending(path: UUID().uuidString)
    }

    private var sample: Ledger {
        var ledger = Ledger.initial
        var expense = TestData.expense(82_500, on: "2026-12-25")
        expense.memo = "Phở, \"đặc biệt\""
        ledger.expenses = [expense]
        ledger.fixedCosts = [FixedCost(categoryId: "internet", prices: [.init(from: YearMonth(year: 2026, month: 1), amountVND: 5)], dayOfMonth: 7, start: TestData.day("2026-01-07"))]
        return ledger
    }

    @Test func savedDataIsReadByANewRepository() async throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let sample = sample
        try await LocalLedgerRepository(directory: directory).save([.replaceAll(sample)])
        #expect(try await LocalLedgerRepository(directory: directory).load() == sample)
    }

    @Test func damagedFileIsReportedAndNotReplaced() async throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let file = directory.appending(path: "ledger.json")
        try Data("broken".utf8).write(to: file)
        let repository = LocalLedgerRepository(directory: directory)
        await #expect(throws: LedgerError.unreadable) { try await repository.load() }
        await #expect(throws: LedgerError.unreadable) { try await repository.save([.setMajorLimit(1)]) }
        #expect(try Data(contentsOf: file) == Data("broken".utf8))
    }

    @Test func newerVersionIsRejected() throws {
        var ledger = Ledger.initial
        ledger.version = Ledger.currentVersion + 1
        let data = try LedgerCoding.encode(ledger)
        #expect(throws: LedgerError.newerVersion) { try LedgerCoding.decode(data) }
    }

    @Test func csvKeepsQuotesCommasAndLines() {
        let rows = [["a,b", "say \"hi\"", "line\nbreak"], ["phở", "", "x"]]
        #expect(CSV.parse(CSV.write(rows)) == rows)
        #expect(CSV.parse("a,b\r\nc,d") == [["a", "b"], ["c", "d"]])
    }

    @Test func exportLeavesOutDeletedAndNamesPeople() throws {
        var ledger = sample
        ledger.expenses[0].paidBy = Person.second.id
        var deleted = TestData.expense(1, on: "2026-12-24")
        deleted.deletedAt = TestData.now
        ledger.expenses.append(deleted)
        let rows = CSV.parse(LedgerExport.expensesCSV(ledger))
        #expect(rows.count == 2)
        #expect(Array(rows[1].prefix(5)) == ["2026-12-25", "Lunch", "82500", "Phở, \"đặc biệt\"", "Person 2"])
        #expect(CSV.parse(LedgerExport.fixedCostsCSV(ledger)).count == 2)
        #expect(CSV.parse(LedgerExport.categoriesCSV(ledger)).count == ledger.categories.count + 1)
    }

    @Test func previousCopyRecoversADamagedFile() async throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appending(path: "ledger.json")
        let sample = sample
        try await LocalLedgerRepository(directory: directory).save([.replaceAll(sample)])
        try await LocalLedgerRepository(directory: directory).save([.setMajorLimit(1)])
        try Data("broken".utf8).write(to: file)

        let repository = LocalLedgerRepository(directory: directory)
        let previous = try await repository.loadPrevious()
        #expect(previous == sample)
        try await repository.save([.replaceAll(previous)])
        #expect(try await LocalLedgerRepository(directory: directory).load() == sample)
        #expect(try Data(contentsOf: directory.appending(path: "ledger-damaged.json")) == Data("broken".utf8))
    }

    @Test func readsTheLastDayOfABuild() {
        let plist = """
        noise<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict>
        <key>ExpirationDate</key><date>2027-01-01T00:00:00Z</date></dict></plist>noise
        """
        #expect(BuildInfo.expirationDate(in: Data(plist.utf8)) == Date(timeIntervalSince1970: 1_798_761_600))
        #expect(BuildInfo.expirationDate(in: Data("noise".utf8)) == nil)
    }
}
