import Foundation

public enum CodexPaths {
    public static func defaultCodexHome() -> URL {
        if let value = ProcessInfo.processInfo.environment["CODEX_HOME"], !value.isEmpty {
            return URL(fileURLWithPath: value, isDirectory: true)
        }
        return URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true)
            .appendingPathComponent(".codex", isDirectory: true)
    }

    public static func stateDatabaseCandidates(codexHome: URL) -> [URL] {
        [
            codexHome.appendingPathComponent("sqlite/state_5.sqlite"),
            codexHome.appendingPathComponent("state_5.sqlite")
        ]
    }

    public static func firstExistingStateDatabase(codexHome: URL) -> URL? {
        stateDatabaseCandidates(codexHome: codexHome)
            .filter { FileManager.default.fileExists(atPath: $0.path) }
            .max { lhs, rhs in
                modificationDate(lhs) < modificationDate(rhs)
            }
    }

    private static func modificationDate(_ url: URL) -> Date {
        (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate)
            ?? .distantPast
    }
}
