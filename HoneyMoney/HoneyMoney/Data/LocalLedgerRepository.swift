import Foundation

actor LocalLedgerRepository: LedgerRepository {
    private let fileURL: URL
    private let previousURL: URL
    private let damagedURL: URL
    private var hasKeptFile = false
    private var ledger: Ledger?

    init(directory: URL) {
        fileURL = directory.appending(path: "ledger.json")
        previousURL = directory.appending(path: "ledger-previous.json")
        damagedURL = directory.appending(path: "ledger-damaged.json")
    }

    func load() async throws -> Ledger {
        if let ledger { return ledger }
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            ledger = .initial
            return .initial
        }
        let data: Data
        do {
            data = try Data(contentsOf: fileURL)
        } catch {
            throw LedgerError.unavailable
        }
        let loaded = try LedgerCoding.decode(data)
        ledger = loaded
        return loaded
    }

    func loadPrevious() async throws -> Ledger {
        do {
            return try LedgerCoding.decode(try Data(contentsOf: previousURL))
        } catch {
            throw LedgerError.noPreviousCopy
        }
    }

    func save(_ changes: [LedgerChange]) async throws {
        var changed: Ledger
        if case .replaceAll(let replacement) = changes.first {
            changed = replacement
        } else {
            changed = try await load()
        }
        changed.apply(changes)
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try keepCurrentFile()
            try LedgerCoding.encode(changed).write(to: fileURL, options: [.atomic, .completeFileProtection])
        } catch {
            throw LedgerError.notSaved
        }
        ledger = changed
    }

    private func keepCurrentFile() throws {
        guard !hasKeptFile, FileManager.default.fileExists(atPath: fileURL.path) else { return }
        let target = ledger == nil ? damagedURL : previousURL
        try Data(contentsOf: fileURL).write(to: target, options: [.atomic, .completeFileProtection])
        hasKeptFile = true
    }
}
