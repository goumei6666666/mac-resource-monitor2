import Foundation

/// Presentation-layer boundary that receives snapshots and 60-second history
/// without depending on OS APIs or collectors (F-5.1).
@MainActor
public protocol MonitorRenderer: AnyObject {
    func render(latest: SystemSnapshot, history: [SystemSnapshot])
}

/// Read-only source of `SystemSnapshot` values (F-1.1, F-6.1).
/// Step 1 uses `DummySnapshotGenerator`; later steps provide real OS collectors.
public protocol SnapshotProviding {
    mutating func nextSnapshot(at timestamp: Date) -> SystemSnapshot
}
