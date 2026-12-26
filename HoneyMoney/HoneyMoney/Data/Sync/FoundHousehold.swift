import Foundation

nonisolated struct FoundHousehold: Hashable, Sendable {
    let role: SyncRole
    let zoneOwner: String?
    let ownerPersonId: String?

    func personId(in people: [Person]) -> String? {
        guard let ownerPersonId else { return nil }
        return role == .owner ? ownerPersonId : people.first { $0.id != ownerPersonId }?.id
    }
}
