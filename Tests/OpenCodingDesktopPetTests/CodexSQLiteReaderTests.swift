import Foundation
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("CodexSQLiteReader")
struct CodexSQLiteReaderTests {
    @Test("reader uses recency and extended thread metadata when available")
    func readsExtendedMetadata() throws {
        let db = try temporaryDirectory().appendingPathComponent("state.sqlite")
        defer { try? FileManager.default.removeItem(at: db.deletingLastPathComponent()) }
        try runSQLite(db, """
        create table threads (
            id text primary key,
            rollout_path text not null,
            title text not null,
            cwd text not null,
            updated_at integer not null,
            preview text not null default '',
            model text,
            agent_role text,
            recency_at_ms integer not null default 0
        );
        insert into threads (id, rollout_path, title, cwd, updated_at, preview, model, agent_role, recency_at_ms)
        values
          ('older', '/tmp/older.jsonl', 'Older', '/tmp/old', 10, 'old preview', 'gpt-old', 'worker', 1000),
          ('newer', '/tmp/newer.jsonl', 'Newer', '/tmp/new', 20, 'new preview', 'gpt-new', 'default', 3000);
        """)

        let records = try CodexSQLiteReader(databaseURL: db).readRecentThreads(limit: 2)

        #expect(records.map(\.id) == ["newer", "older"])
        #expect(records[0].preview == "new preview")
        #expect(records[0].model == "gpt-new")
        #expect(records[0].agentRole == "default")
        #expect(records[0].recencyAt == Date(timeIntervalSince1970: 3))
    }

    @Test("reader falls back when recency and preview columns are absent")
    func readsLegacySchema() throws {
        let db = try temporaryDirectory().appendingPathComponent("state.sqlite")
        defer { try? FileManager.default.removeItem(at: db.deletingLastPathComponent()) }
        try runSQLite(db, """
        create table threads (
            id text primary key,
            rollout_path text not null,
            title text not null,
            cwd text not null,
            updated_at integer not null
        );
        insert into threads (id, rollout_path, title, cwd, updated_at)
        values ('legacy', '/tmp/legacy.jsonl', 'Legacy', '/tmp/project', 42);
        """)

        let records = try CodexSQLiteReader(databaseURL: db).readRecentThreads(limit: 1)

        #expect(records[0].id == "legacy")
        #expect(records[0].preview == "")
        #expect(records[0].model == nil)
        #expect(records[0].agentRole == nil)
        #expect(records[0].recencyAt == Date(timeIntervalSince1970: 42))
    }

    @Test("reader uses updated_at_ms when recency column is absent")
    func readsUpdatedAtMillisecondsSchema() throws {
        let db = try temporaryDirectory().appendingPathComponent("state.sqlite")
        defer { try? FileManager.default.removeItem(at: db.deletingLastPathComponent()) }
        try runSQLite(db, """
        create table threads (
            id text primary key,
            rollout_path text not null,
            title text not null,
            cwd text not null,
            updated_at integer not null,
            updated_at_ms integer not null
        );
        insert into threads (id, rollout_path, title, cwd, updated_at, updated_at_ms)
        values ('current', '/tmp/current.jsonl', 'Current', '/tmp/project', 42, 42042);
        """)

        let records = try CodexSQLiteReader(databaseURL: db).readRecentThreads(limit: 1)

        #expect(records[0].id == "current")
        #expect(records[0].recencyAt == Date(timeIntervalSince1970: 42.042))
    }

    @Test("reader preserves thread rows with multiline title and preview")
    func readsMultilineThreadFields() throws {
        let db = try temporaryDirectory().appendingPathComponent("state.sqlite")
        defer { try? FileManager.default.removeItem(at: db.deletingLastPathComponent()) }
        try runSQLite(db, """
        create table threads (
            id text primary key,
            rollout_path text not null,
            title text not null,
            cwd text not null,
            updated_at integer not null,
            preview text not null default '',
            model text,
            agent_role text,
            recency_at_ms integer not null default 0
        );
        insert into threads (id, rollout_path, title, cwd, updated_at, preview, model, agent_role, recency_at_ms)
        values (
          'current',
          '/tmp/current.jsonl',
          'Goal title
        Referenced image files:
        - image-1.png',
          '/tmp/project',
          42,
          'First line
        Second line',
          'gpt-new',
          'default',
          42042
        );
        """)

        let records = try CodexSQLiteReader(databaseURL: db).readRecentThreads(limit: 1)

        #expect(records.count == 1)
        #expect(records[0].id == "current")
        #expect(records[0].title.contains("Referenced image files"))
        #expect(records[0].preview.contains("Second line"))
    }

    @Test("CodexPaths chooses the newest existing state database")
    func choosesNewestStateDatabase() throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let sqliteRoot = root.appendingPathComponent("sqlite", isDirectory: true)
        try FileManager.default.createDirectory(at: sqliteRoot, withIntermediateDirectories: true)
        let oldDB = sqliteRoot.appendingPathComponent("state_5.sqlite")
        let newDB = root.appendingPathComponent("state_5.sqlite")
        FileManager.default.createFile(atPath: oldDB.path, contents: Data("old".utf8))
        FileManager.default.createFile(atPath: newDB.path, contents: Data("new".utf8))
        try FileManager.default.setAttributes(
            [.modificationDate: Date(timeIntervalSince1970: 100)],
            ofItemAtPath: oldDB.path
        )
        try FileManager.default.setAttributes(
            [.modificationDate: Date(timeIntervalSince1970: 200)],
            ofItemAtPath: newDB.path
        )

        #expect(CodexPaths.firstExistingStateDatabase(codexHome: root) == newDB)
    }

    private func temporaryDirectory() throws -> URL {
        let url = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func runSQLite(_ db: URL, _ sql: String) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/sqlite3")
        process.arguments = [db.path, sql]
        try process.run()
        process.waitUntilExit()
        #expect(process.terminationStatus == 0)
    }
}
