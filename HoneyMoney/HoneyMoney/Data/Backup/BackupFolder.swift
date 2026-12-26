import CryptoKit
import Foundation

actor BackupFolder {
    static let phoneLength = 4

    private let phone: String
    private let locate: @Sendable () -> URL?
    private let upload: @Sendable (URL) throws -> BackupUpload

    init(
        phone: String,
        locate: @escaping @Sendable () -> URL?,
        upload: @escaping @Sendable (URL) throws -> BackupUpload = BackupFolder.iCloudUpload
    ) {
        self.phone = phone
        self.locate = locate
        self.upload = upload
    }

    static func iCloudDrive(containerId: String, phone: String) -> BackupFolder {
        BackupFolder(phone: phone, locate: {
            FileManager.default.url(forUbiquityContainerIdentifier: containerId)?.appending(path: "Documents", directoryHint: .isDirectory)
        })
    }

    func status() throws -> BackupStatus {
        let folder = try open()
        let files = try savedFiles(in: folder)
        guard let last = files.keys.max(), let file = files[last] else { return BackupStatus(folder: folder) }
        return BackupStatus(folder: folder, lastDay: last, upload: try upload(file))
    }

    func latest() async throws -> FoundBackup? {
        let folder = try open()
        let names = Set(try fileNames(in: folder).map(\.name))
        let days = Dictionary(grouping: names) { $0.day }.sorted { $0.key > $1.key }
        for (day, names) in days {
            var found: [Ledger] = []
            for name in names {
                let data = try await ImportedFile.read(folder.appending(path: name.text))
                do {
                    found.append(try LedgerCoding.decode(data))
                } catch is LedgerError {
                    continue
                }
            }
            if let ledger = found.max(by: { $0.expenses.count < $1.expenses.count }) {
                return FoundBackup(day: day, ledger: ledger)
            }
        }
        return nil
    }

    func backUpIfDue(_ ledger: Ledger, on day: Day, lastDigest: String?) throws -> String? {
        let folder = try open()
        let saved = try savedFiles(in: folder)
        guard saved[day] == nil else { return lastDigest }
        let data = try LedgerCoding.encode(ledger)
        let digest = Self.digest(of: data)
        guard saved.isEmpty || digest != lastDigest else { return lastDigest }
        try save(data, on: day, in: folder)
        return digest
    }

    func backUp(_ ledger: Ledger, on day: Day) throws -> String {
        let data = try LedgerCoding.encode(ledger)
        try save(data, on: day, in: try open())
        return Self.digest(of: data)
    }

    private func open() throws -> URL {
        guard let folder = locate() else { throw BackupError.noDrive }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        } catch {
            throw BackupError.notSaved
        }
        return folder
    }

    private func savedFiles(in folder: URL) throws -> [Day: URL] {
        let own = try fileNames(in: folder).filter { $0.name.phone == phone }
        return Dictionary(own.map { ($0.name.day, $0.file) }, uniquingKeysWith: { first, _ in first })
    }

    private func fileNames(in folder: URL) throws -> [(name: BackupFileName, file: URL)] {
        try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .compactMap { file in BackupFileName(file.lastPathComponent).map { ($0, file) } }
    }

    private func save(_ data: Data, on day: Day, in folder: URL) throws {
        let target = folder.appending(path: BackupFileName(day: day, phone: phone).text)
        try coordinate(target, options: .forReplacing) { try data.write(to: $0, options: .atomic) }
        let files = try savedFiles(in: folder)
        for expired in BackupRetention.expired(Set(files.keys)) {
            guard let file = files[expired] else { continue }
            try coordinate(file, options: .forDeleting) { try FileManager.default.removeItem(at: $0) }
        }
    }

    private func coordinate(_ url: URL, options: NSFileCoordinator.WritingOptions, _ body: (URL) throws -> Void) throws {
        var coordinationError: NSError?
        var result: Result<Void, any Error> = .failure(BackupError.notSaved)
        NSFileCoordinator().coordinate(writingItemAt: url, options: options, error: &coordinationError) { url in
            result = Result { try body(url) }
        }
        if let coordinationError { throw coordinationError }
        try result.get()
    }

    private static func digest(of data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    private static func iCloudUpload(of file: URL) throws -> BackupUpload {
        let values = try file.resourceValues(forKeys: [.isUbiquitousItemKey, .ubiquitousItemIsUploadedKey, .ubiquitousItemUploadingErrorKey])
        guard values.isUbiquitousItem ?? false else { return .done }
        if let error = values.ubiquitousItemUploadingError, error.code == NSUbiquitousFileNotUploadedDueToQuotaError {
            return .storageFull
        }
        return values.ubiquitousItemIsUploaded ?? false ? .done : .waiting
    }
}
