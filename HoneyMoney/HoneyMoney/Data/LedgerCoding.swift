import Foundation

nonisolated enum LedgerCoding {
    private struct VersionOnly: Decodable {
        let version: Int
    }

    static func encode(_ ledger: Ledger) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(ledger)
    }

    static func decode(_ data: Data) throws -> Ledger {
        let decoder = JSONDecoder()
        guard let found = try? decoder.decode(VersionOnly.self, from: data) else {
            throw LedgerError.unreadable
        }
        guard found.version <= Ledger.currentVersion else {
            throw LedgerError.newerVersion
        }
        do {
            return try decoder.decode(Ledger.self, from: data)
        } catch {
            throw LedgerError.unreadable
        }
    }
}
