import CloudKit
import Foundation

nonisolated enum CloudSettings {
    static let isEnabled = false
    static let containerId = "iCloud.com.havinhdat.honeymoney"
    static let zoneName = "Household"

    static func zoneId(owner: String?) -> CKRecordZone.ID {
        CKRecordZone.ID(zoneName: zoneName, ownerName: owner ?? CKCurrentUserDefaultName)
    }
}
