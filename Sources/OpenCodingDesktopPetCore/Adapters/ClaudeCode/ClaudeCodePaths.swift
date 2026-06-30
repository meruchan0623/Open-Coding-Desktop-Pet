import Foundation

public enum ClaudeCodePaths {
    public static func defaultClaudeHome() -> URL {
        if let value = ProcessInfo.processInfo.environment["CLAUDE_CODE_HOME"], !value.isEmpty {
            return URL(fileURLWithPath: value, isDirectory: true)
        }
        return URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true)
            .appendingPathComponent(".claude", isDirectory: true)
    }

    public static func projectsDirectory(claudeHome: URL) -> URL {
        claudeHome.appendingPathComponent("projects", isDirectory: true)
    }

    /// Returns session JSONL files from all project directories, sorted by modification date descending.
    public static func recentSessionFiles(
        claudeHome: URL,
        maxProjects: Int = 10,
        maxSessionsPerProject: Int = 3
    ) -> [URL] {
        let projectsDir = projectsDirectory(claudeHome: claudeHome)
        guard FileManager.default.fileExists(atPath: projectsDir.path) else {
            return []
        }

        let projectURLs: [URL]
        do {
            projectURLs = try FileManager.default.contentsOfDirectory(
                at: projectsDir,
                includingPropertiesForKeys: [.contentModificationDateKey],
                options: [.skipsHiddenFiles]
            )
        } catch {
            return []
        }

        let sortedProjects = projectURLs
            .filter { $0.hasDirectoryPath }
            .sorted { lhs, rhs in
                let lhsDate = Self.directoryModificationDate(lhs)
                let rhsDate = Self.directoryModificationDate(rhs)
                return lhsDate > rhsDate
            }

        var result: [URL] = []
        for projectURL in sortedProjects.prefix(maxProjects) {
            let jsonlFiles: [URL]
            do {
                jsonlFiles = try FileManager.default.contentsOfDirectory(
                    at: projectURL,
                    includingPropertiesForKeys: [.contentModificationDateKey],
                    options: [.skipsHiddenFiles]
                )
            } catch {
                continue
            }

            let sessionFiles = jsonlFiles
                .filter { $0.pathExtension == "jsonl" }
                .sorted { lhs, rhs in
                    let lhsDate = Self.modificationDate(lhs)
                    let rhsDate = Self.modificationDate(rhs)
                    return lhsDate > rhsDate
                }
                .prefix(maxSessionsPerProject)

            result.append(contentsOf: sessionFiles)
        }

        return result.sorted { lhs, rhs in
            Self.modificationDate(lhs) > Self.modificationDate(rhs)
        }
    }

    /// Returns the single most recent session JSONL file.
    public static func firstExistingSessionFile(claudeHome: URL) -> URL? {
        recentSessionFiles(claudeHome: claudeHome, maxProjects: 1, maxSessionsPerProject: 1).first
    }

    public static func sessionsDirectory(claudeHome: URL) -> URL {
        claudeHome.appendingPathComponent("sessions", isDirectory: true)
    }

    /// Parses a project slug (directory name under ~/.claude/projects/) back to a project path.
    /// Slugs replace `/` with `-` in the full path.
    public static func projectPath(from directoryName: String) -> String {
        "/" + directoryName.replacingOccurrences(of: "-", with: "/")
    }

    public static func modificationDate(_ url: URL) -> Date {
        (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate)
            ?? .distantPast
    }

    private static func directoryModificationDate(_ url: URL) -> Date {
        guard let enumerator = FileManager.default.enumerator(
            at: url,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else {
            return .distantPast
        }

        var latestDate: Date = .distantPast
        for case let fileURL as URL in enumerator {
            let date = modificationDate(fileURL)
            if date > latestDate {
                latestDate = date
            }
        }
        return latestDate
    }
}
