import Foundation

nonisolated enum SyncValue: Codable, Hashable, Sendable {
    case text(String)
    case number(Int64)
    case milliseconds(Int64)
}

nonisolated struct SyncFields: Codable, Hashable, Sendable {
    let kind: SyncKind
    let recordName: String
    var plain: [String: SyncValue] = [:]
    var encrypted: [String: SyncValue] = [:]
}

nonisolated enum SyncFieldError: Error, Equatable {
    case invalidField(String)
}
