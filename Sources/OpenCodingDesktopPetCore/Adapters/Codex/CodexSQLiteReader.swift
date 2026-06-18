import Foundation

public struct CodexThreadRecord: Equatable, Sendable {
    public var id: String
    public var rolloutPath: String
    public var title: String
    public var cwd: String
    public var updatedAt: Date

    public init(id: String, rolloutPath: String, title: String, cwd: String, updatedAt: Date) {
        self.id = id
        self.rolloutPath = rolloutPath
        self.title = title
        self.cwd = cwd
        self.updatedAt = updatedAt
    }
}

public enum CodexSQLiteReaderError: Error, Equatable, Sendable {
    case databaseMissing
    case sqliteFailed(String)
}

public struct CodexSQLiteReader: Sendable {
    private let databaseURL: URL?

    public init(databaseURL: URL?) {
        self.databaseURL = databaseURL
    }

    public func readRecentThreads(limit: Int = 20) throws -> [CodexThreadRecord] {
        guard let databaseURL else {
            throw CodexSQLiteReaderError.databaseMissing
        }

        let query = """
        select id, rollout_path, title, cwd, updated_at
        from threads
        order by updated_at desc
        limit \(max(1, limit));
        """

        let output = try runSQLite(databaseURL: databaseURL, query: query)
        return output
            .split(separator: "\n", omittingEmptySubsequences: true)
            .compactMap { line in
                let parts = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
                guard parts.count >= 5 else { return nil }
                let updatedSeconds = TimeInterval(Int(parts[4]) ?? 0)
                return CodexThreadRecord(
                    id: parts[0],
                    rolloutPath: parts[1],
                    title: parts[2],
                    cwd: parts[3],
                    updatedAt: Date(timeIntervalSince1970: updatedSeconds)
                )
            }
    }

    private func runSQLite(databaseURL: URL, query: String) throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/sqlite3")
        process.arguments = [
            "-readonly",
            "-separator", "\t",
            databaseURL.path,
            query
        ]

        let stdout = Pipe()
        let stderr = Pipe()
        process.standardOutput = stdout
        process.standardError = stderr

        try process.run()
        process.waitUntilExit()

        let output = String(data: stdout.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        let error = String(data: stderr.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""

        guard process.terminationStatus == 0 else {
            throw CodexSQLiteReaderError.sqliteFailed(error.trimmingCharacters(in: .whitespacesAndNewlines))
        }

        return output
    }
}
