import CloudKit
import Foundation

nonisolated enum HouseholdInvitation: Sendable {
    case cloudKit(CKShare, CKContainer)
    case simulated
}

nonisolated enum JoinRequest: Sendable {
    case cloudKit(CKShare.Metadata)
    case simulated
}

nonisolated enum HouseholdCloudError: Error, Equatable {
    case notReachable
    case noAccount
    case ownInvitation
    case noInvitation
}

nonisolated protocol HouseholdCloud: Sendable {
    func start() async
    func sendSoon() async
    func syncNow() async
    func findHousehold() async throws -> FoundHousehold?
    func invite() async throws -> HouseholdInvitation
    func accept(_ request: JoinRequest) async throws -> String?
    func endShare() async throws
    func stop(leaving: Bool) async
}
