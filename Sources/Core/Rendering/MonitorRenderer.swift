import Foundation

/// Presentation-layer boundary that receives snapshots and 60-second history
/// without depending on OS APIs or collectors (F-5.1).
@MainActor
public protocol MonitorRenderer: AnyObject {
    func render(latest: SystemSnapshot, history: [SystemSnapshot])
}

/// Read-only source of `SystemSnapshot` values (F-1.1, F-6.1).
/// Supports profile-aware collection for dynamic polling and module pausing (F-7.1〜F-7.4).
public protocol SnapshotProviding {
    mutating func nextSnapshot(at timestamp: Date) -> SystemSnapshot
    mutating func nextSnapshot(at timestamp: Date, profile: CollectionProfile) -> SystemSnapshot
}

public extension SnapshotProviding {
    mutating func nextSnapshot(at timestamp: Date, profile: CollectionProfile) -> SystemSnapshot {
        nextSnapshot(at: timestamp)
    }
}
