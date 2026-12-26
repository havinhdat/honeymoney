import Foundation

nonisolated enum BackupError: Error, Equatable {
    case noDrive
    case notSaved
}

nonisolated enum BackupUpload: Sendable {
    case done
    case waiting
    case storageFull
}

nonisolated struct BackupStatus: Equatable, Sendable {
    var folder: URL?
    var lastDay: Day?
    var upload = BackupUpload.done
}
