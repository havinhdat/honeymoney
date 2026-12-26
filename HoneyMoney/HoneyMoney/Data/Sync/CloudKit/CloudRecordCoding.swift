import CloudKit
import Foundation

nonisolated enum CloudRecordCoding {
    static func write(_ fields: SyncFields, to record: CKRecord) {
        for key in SyncCoding.plainKeys[fields.kind] ?? [] {
            switch fields.plain[key] {
            case .text(let text): record[key] = text
            case .number(let number): record[key] = number
            case .milliseconds(let value): record[key] = Date(timeIntervalSince1970: Double(value) / 1000)
            case nil: record[key] = nil as String?
            }
        }
        for key in SyncCoding.encryptedKeys[fields.kind] ?? [] {
            switch fields.encrypted[key] {
            case .text(let text): record.encryptedValues[key] = text
            case .number(let number): record.encryptedValues[key] = number
            case .milliseconds(let value): record.encryptedValues[key] = Date(timeIntervalSince1970: Double(value) / 1000)
            case nil: record.encryptedValues[key] = nil as String?
            }
        }
    }

    static func fields(of record: CKRecord) throws -> SyncFields {
        guard let kind = SyncKind(rawValue: record.recordType) else { throw SyncFieldError.invalidField("recordType") }
        var fields = SyncFields(kind: kind, recordName: record.recordID.recordName)
        for key in SyncCoding.plainKeys[kind] ?? [] {
            fields.plain[key] = value(record[key])
        }
        for key in SyncCoding.encryptedKeys[kind] ?? [] {
            fields.encrypted[key] = value(record.encryptedValues[key])
        }
        return fields
    }

    private static func value(_ stored: (any CKRecordValueProtocol)?) -> SyncValue? {
        switch stored {
        case let text as String: .text(text)
        case let date as Date: .milliseconds(Int64((date.timeIntervalSince1970 * 1000).rounded()))
        case let number as Int64: .number(number)
        default: nil
        }
    }
}
