import Foundation

nonisolated enum ImportedFile {
    @concurrent static func read(_ url: URL) async throws -> Data {
        let hasAccess = url.startAccessingSecurityScopedResource()
        defer {
            if hasAccess { url.stopAccessingSecurityScopedResource() }
        }
        var coordinationError: NSError?
        var data: Data?
        NSFileCoordinator().coordinate(readingItemAt: url, error: &coordinationError) { url in
            data = FileManager.default.contents(atPath: url.path)
        }
        guard let data else { throw ImportError.unreadable }
        return data
    }

    static func text(_ data: Data) throws -> String {
        guard let text = String(data: data, encoding: .utf8) else { throw ImportError.unreadable }
        return text
    }
}
