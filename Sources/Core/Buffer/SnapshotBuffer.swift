import Foundation

/// Fixed-capacity ring buffer holding the most recent system snapshots (F-4.1).
/// Defaults to 60 entries (60 seconds at 1.0s polling).
public struct SnapshotBuffer: Sendable {
    public static let defaultCapacity = 60

    public let maxCapacity: Int
    private var storage: [SystemSnapshot?]
    private var writeIndex: Int = 0
    public private(set) var count: Int = 0

    public var isEmpty: Bool {
        count == 0
    }

    public init(capacity: Int = SnapshotBuffer.defaultCapacity) {
        let safeCapacity = max(1, capacity)
        self.maxCapacity = safeCapacity
        self.storage = Array(repeating: nil, count: safeCapacity)
    }

    /// Appends a snapshot in O(1), overwriting the oldest entry when full.
    public mutating func append(_ snapshot: SystemSnapshot) {
        storage[writeIndex] = snapshot
        writeIndex = (writeIndex + 1) % maxCapacity
        if count < maxCapacity {
            count += 1
        }
    }

    /// Returns the most recently appended snapshot, or `nil` if empty.
    public func latest() -> SystemSnapshot? {
        guard count > 0 else {
            return nil
        }
        let latestIndex = (writeIndex - 1 + maxCapacity) % maxCapacity
        return storage[latestIndex]
    }

    /// Returns all buffered snapshots in chronological order (oldest to newest).
    public func getHistory() -> [SystemSnapshot] {
        guard count > 0 else {
            return []
        }
        var result: [SystemSnapshot] = []
        result.reserveCapacity(count)

        let startIndex = count < maxCapacity ? 0 : writeIndex
        for offset in 0..<count {
            let index = (startIndex + offset) % maxCapacity
            if let snapshot = storage[index] {
                result.append(snapshot)
            }
        }
        return result
    }

    /// Clears all buffered snapshots.
    public mutating func clear() {
        storage = Array(repeating: nil, count: maxCapacity)
        writeIndex = 0
        count = 0
    }
}
