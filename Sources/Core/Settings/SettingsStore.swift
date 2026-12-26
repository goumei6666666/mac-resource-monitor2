import Foundation

/// Persists `MonitorSettings` atomically as local JSON in Application Support (F-8.2, F-8.1).
public struct SettingsStore: Sendable {
    public let fileURL: URL

    public init(fileURL: URL = SettingsStore.defaultURL()) {
        self.fileURL = fileURL
    }

    public static func defaultURL(fileManager: FileManager = .default) -> URL {
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support", isDirectory: true)
        return appSupport
            .appendingPathComponent("NotchMonitor", isDirectory: true)
            .appendingPathComponent("settings.json", isDirectory: false)
    }

    /// Loads persisted settings, safely falling back to `.default` if missing or unreadable.
    public func load() -> MonitorSettings {
        guard let data = try? Data(contentsOf: fileURL) else {
            return .default
        }
        let decoder = JSONDecoder()
        guard let decoded = try? decoder.decode(MonitorSettings.self, from: data) else {
            return .default
        }
        return decoded
    }

    /// Writes settings atomically to disk, creating parent directories if needed.
    public func save(_ settings: MonitorSettings) throws {
        let directory = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(settings)
        try data.write(to: fileURL, options: [.atomic])
    }
}
