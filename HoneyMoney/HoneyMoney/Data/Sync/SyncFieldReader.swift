import Foundation

nonisolated struct SyncFieldReader: Sendable {
    private let values: [String: SyncValue]

    init(plain: [String: SyncValue], encrypted: [String: SyncValue]) {
        values = plain.merging(encrypted) { first, _ in first }
    }

    func optionalText(_ key: String) -> String? {
        if case .text(let text) = values[key] { text } else { nil }
    }

    func text(_ key: String) throws -> String {
        guard let text = optionalText(key) else { throw SyncFieldError.invalidField(key) }
        return text
    }

    func number(_ key: String) throws -> Int {
        guard case .number(let number) = values[key] else { throw SyncFieldError.invalidField(key) }
        return Int(number)
    }

    func flag(_ key: String) throws -> Bool {
        try number(key) != 0
    }

    func optionalDate(_ key: String) -> Date? {
        if case .milliseconds(let value) = values[key] { Date(timeIntervalSince1970: Double(value) / 1000) } else { nil }
    }

    func date(_ key: String) throws -> Date {
        guard let date = optionalDate(key) else { throw SyncFieldError.invalidField(key) }
        return date
    }

    func optionalDay(_ key: String) throws -> Day? {
        guard let text = optionalText(key) else { return nil }
        guard let day = Day(text: text) else { throw SyncFieldError.invalidField(key) }
        return day
    }

    func day(_ key: String) throws -> Day {
        guard let day = try optionalDay(key) else { throw SyncFieldError.invalidField(key) }
        return day
    }

    func decimal(_ key: String) throws -> Decimal {
        guard let value = Decimal(string: try text(key), locale: Locale(identifier: "en_US_POSIX")) else {
            throw SyncFieldError.invalidField(key)
        }
        return value
    }
}
