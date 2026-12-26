import Foundation

nonisolated struct BackupFileName: Hashable, Sendable {
    private static let prefix = "Automatic backup "
    private static let suffix = ".json"
    private static let placeholderSuffix = ".icloud"

    let day: Day
    let phone: String

    init(day: Day, phone: String) {
        self.day = day
        self.phone = phone
    }

    init?(_ fileName: String) {
        var name = Substring(fileName)
        if name.hasPrefix("."), name.hasSuffix(Self.placeholderSuffix) {
            name = name.dropFirst().dropLast(Self.placeholderSuffix.count)
        }
        guard name.hasPrefix(Self.prefix), name.hasSuffix(Self.suffix) else { return nil }
        let parts = name.dropFirst(Self.prefix.count).dropLast(Self.suffix.count).split(separator: " ", omittingEmptySubsequences: false)
        guard parts.count == 2, parts[1].count == BackupFolder.phoneLength, let day = Day(text: String(parts[0])) else { return nil }
        self.init(day: day, phone: String(parts[1]))
        guard text == name else { return nil }
    }

    var text: String {
        Self.prefix + day.text + " " + phone + Self.suffix
    }
}
