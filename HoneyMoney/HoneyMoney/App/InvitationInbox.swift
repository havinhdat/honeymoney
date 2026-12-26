import Observation

@Observable
final class InvitationInbox {
    static let shared = InvitationInbox()

    var request: JoinRequest?
}
