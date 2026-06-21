import Foundation

public struct CodexThreadRecord: Equatable, Sendable {
    public var id: String
    public var rolloutPath: String
    public var title: String
    public var cwd: String
    public var updatedAt: Date
    public var preview: String
    public var model: String?
    public var agentRole: String?
    public var recencyAt: Date

    public init(
        id: String,
        rolloutPath: String,
        title: String,
        cwd: String,
        updatedAt: Date,
        preview: String = "",
        model: String? = nil,
        agentRole: String? = nil,
        recencyAt: Date? = nil
    ) {
        self.id = id
        self.rolloutPath = rolloutPath
        self.title = title
        self.cwd = cwd
        self.updatedAt = updatedAt
        self.preview = preview
        self.model = model
        self.agentRole = agentRole
        self.recencyAt = recencyAt ?? updatedAt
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

        let columns = try tableColumns(databaseURL: databaseURL, table: "threads")
        let previewExpr = columns.contains("preview") ? "preview" : "''"
        let modelExpr = columns.contains("model") ? "coalesce(model, '')" : "''"
        let agentRoleExpr = columns.contains("agent_role") ? "coalesce(agent_role, '')" : "''"
        let recencyExpr: String
        if columns.contains("recency_at_ms") {
            recencyExpr = "recency_at_ms"
        } else if columns.contains("updated_at_ms") {
            recencyExpr = "updated_at_ms"
        } else {
            recencyExpr = "(updated_at * 1000)"
        }

        let query = """
        select
            id as id,
            rollout_path as rollout_path,
            title as title,
            cwd as cwd,
            updated_at as updated_at,
            \(previewExpr) as preview,
            \(modelExpr) as model,
            \(agentRoleExpr) as agent_role,
            \(recencyExpr) as recency_at_ms
        from threads
        order by \(recencyExpr) desc
        limit \(max(1, limit));
        """

        return try runSQLiteJSONRows(databaseURL: databaseURL, query: query)
            .compactMap { row in
                guard let id = row["id"] as? String,
                      let rolloutPath = row["rollout_path"] as? String,
                      let title = row["title"] as? String,
                      let cwd = row["cwd"] as? String
                else {
                    return nil
                }

                let updatedSeconds = TimeInterval(intValue(row["updated_at"]) ?? 0)
                let recencyMilliseconds = TimeInterval(intValue(row["recency_at_ms"]) ?? Int(updatedSeconds * 1000))
                let model = row["model"] as? String
                let agentRole = row["agent_role"] as? String

                return CodexThreadRecord(
                    id: id,
                    rolloutPath: rolloutPath,
                    title: title,
                    cwd: cwd,
                    updatedAt: Date(timeIntervalSince1970: updatedSeconds),
                    preview: row["preview"] as? String ?? "",
                    model: model?.isEmpty == true ? nil : model,
                    agentRole: agentRole?.isEmpty == true ? nil : agentRole,
                    recencyAt: Date(timeIntervalSince1970: recencyMilliseconds / 1000)
                )
            }
    }

    private func tableColumns(databaseURL: URL, table: String) throws -> Set<String> {
        let output = try runSQLite(databaseURL: databaseURL, query: "pragma table_info(\(table));")
        return Set(
            output
                .split(separator: "\n", omittingEmptySubsequences: true)
                .compactMap { line in
                    let parts = line.split(separator: "\t", omittingEmptySubsequences: false)
                    guard parts.count > 1 else { return nil }
                    return String(parts[1])
                }
        )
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

    private func runSQLiteJSONRows(databaseURL: URL, query: String) throws -> [[String: Any]] {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/sqlite3")
        process.arguments = [
            "-readonly",
            "-json",
            databaseURL.path,
            query
        ]

        let stdout = Pipe()
        let stderr = Pipe()
        process.standardOutput = stdout
        process.standardError = stderr

        try process.run()
        process.waitUntilExit()

        let outputData = stdout.fileHandleForReading.readDataToEndOfFile()
        let error = String(data: stderr.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""

        guard process.terminationStatus == 0 else {
            throw CodexSQLiteReaderError.sqliteFailed(error.trimmingCharacters(in: .whitespacesAndNewlines))
        }

        guard !outputData.isEmpty else { return [] }
        guard let rows = try JSONSerialization.jsonObject(with: outputData) as? [[String: Any]] else {
            throw CodexSQLiteReaderError.sqliteFailed("sqlite returned invalid JSON")
        }
        return rows
    }

    private func intValue(_ value: Any?) -> Int? {
        if let value = value as? Int {
            return value
        }
        if let value = value as? NSNumber {
            return value.intValue
        }
        if let value = value as? String {
            return Int(value)
        }
        return nil
    }
}
