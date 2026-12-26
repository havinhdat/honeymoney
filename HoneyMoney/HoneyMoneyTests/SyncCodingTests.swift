import CloudKit
import Foundation
import Testing
@testable import HoneyMoney

struct SyncCodingTests {
    private var fullExpense: Expense {
        var expense = Expense(
            id: "net_2026-12",
            amountVND: 1_700_123,
            day: TestData.day("2026-12-31"),
            categoryId: "holiday",
            memo: "Phở, \"đặc biệt\"\n🐝",
            paidBy: Person.second.id,
            enteredBy: Person.first.id,
            isMajor: true,
            isMajorChosenByUser: true,
            original: OriginalAmount(amount: Decimal(string: "10000.55") ?? 0, currency: "JPY", rate: Decimal(string: "170.0042") ?? 0, rateDay: TestData.day("2026-12-30")),
            fixedCostId: "net",
            createdAt: Date(timeIntervalSince1970: 1_800_000_000.123),
            deletedAt: Date(timeIntervalSince1970: 1_800_000_100.5)
        )
        expense.updatedAt = Date(timeIntervalSince1970: 1_800_000_050.25)
        expense.updatedBy = Person.second.id
        return expense
    }

    private var items: [SyncItem] {
        [
            .expense(fullExpense),
            .expense(TestData.expense(0, on: "2026-01-01")),
            .category(Category(id: "mn-1", name: "Típ", symbol: "banknote", color: .brown, order: 25, archivedAt: TestData.now)),
            .fixedCost(FixedCost(id: "mn-2", categoryId: "internet", memo: "Wifi", asksForAmount: false,
                                 prices: [.init(from: YearMonth(year: 2026, month: 1), amountVND: 200_000)], dayOfMonth: 31,
                                 start: TestData.day("2026-01-31"), end: TestData.day("2027-01-31"), paidBy: Person.first.id,
                                 movesWeekendToMonday: true, createsAfter: TestData.day("2026-12-25"))),
            .person(Person(id: Person.first.id, name: "Minh")),
            .settings(HouseholdSettings(majorLimit: 5_000_000, ownerId: Person.first.id)),
            .settings(HouseholdSettings(majorLimit: 5_000_000, ownerId: nil))
        ]
    }

    private func cloudRecord(_ fields: SyncFields) -> CKRecord {
        CKRecord(recordType: fields.kind.rawValue, recordID: CKRecord.ID(recordName: fields.recordName, zoneID: CloudSettings.zoneId(owner: nil)))
    }

    @Test func eachItemSurvivesACloudKitRecord() throws {
        for item in items {
            let fields = try SyncCoding.encode(SyncRecord(item, updatedAt: TestData.now))
            let record = cloudRecord(fields)
            CloudRecordCoding.write(fields, to: record)
            let read = try CloudRecordCoding.fields(of: record)
            #expect(read == fields)
            #expect(try SyncCoding.encode(SyncCoding.decode(read)) == fields)
        }
    }

    @Test func amountsMemosAndNamesAreEncrypted() throws {
        let secrets = ["1700123", "Phở", "10000.55", "JPY", "170.0042", "Típ", "Wifi", "200000", "Minh"]
        for item in items {
            let plain = try SyncCoding.encode(SyncRecord(item, updatedAt: TestData.now)).plain
            let text = "\(plain)"
            #expect(secrets.allSatisfy { !text.contains($0) }, "\(text)")
        }
    }

    @Test func eachFieldHasADeclaredKey() throws {
        for item in items {
            let fields = try SyncCoding.encode(SyncRecord(item, updatedAt: TestData.now))
            #expect(Set(fields.plain.keys).isSubset(of: SyncCoding.plainKeys[fields.kind] ?? []))
            #expect(Set(fields.encrypted.keys).isSubset(of: SyncCoding.encryptedKeys[fields.kind] ?? []))
        }
    }

    @Test func removedValueIsClearedInAnExistingRecord() throws {
        var expense = fullExpense
        let first = try SyncCoding.encode(SyncRecord(.expense(expense), updatedAt: TestData.now))
        let record = cloudRecord(first)
        CloudRecordCoding.write(first, to: record)
        expense.deletedAt = nil
        expense.original = nil
        CloudRecordCoding.write(try SyncCoding.encode(SyncRecord(.expense(expense), updatedAt: TestData.now)), to: record)
        let read = try SyncCoding.decode(CloudRecordCoding.fields(of: record)).item.expense
        #expect(read?.deletedAt == nil)
        #expect(read?.original == nil)
    }

    @Test func recordFromANewerVersionIsAnError() throws {
        var fields = try SyncCoding.encode(SyncRecord(items[2], updatedAt: TestData.now))
        fields.plain["color"] = .text("silver")
        #expect(throws: SyncFieldError.invalidField("color")) { try SyncCoding.decode(fields) }
        let unknown = CKRecord(recordType: "Budget")
        #expect(throws: SyncFieldError.invalidField("recordType")) { try CloudRecordCoding.fields(of: unknown) }
    }
}
