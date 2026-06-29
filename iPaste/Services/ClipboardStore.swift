import Foundation
import SQLite3

final class ClipboardStore {
    static let shared = ClipboardStore()

    private var db: OpaquePointer?
    private let queue = DispatchQueue(label: "com.local.ipaste.sqlite")
    private let encryption = EncryptionService.shared
    private let databaseURL: URL

    private convenience init() {
        self.init(databaseURL: AppPaths.databaseURL)
    }

    init(databaseURL: URL) {
        self.databaseURL = databaseURL
        AppPaths.prepareDirectories()
        open()
        migrate()
    }

    deinit {
        sqlite3_close(db)
    }

    func insert(type: ClipboardRecordType, plainPayload: Data, previewText: String, sourceBundleID: String, sourceAppName: String, imageOriginalPath: String? = nil, imageThumbnailPath: String? = nil, encrypted: Bool = true, createdAt: Date = Date(), isPinned: Bool = false) {
        queue.sync {
            let id = UUID().uuidString
            let encryptedPayload = encrypted ? (try? encryption.encrypt(plainPayload)) : plainPayload
            let hash = Hashing.sha256Hex(plainPayload)
            let sql = """
            INSERT INTO clipboard_records
            (id, type, created_at, source_bundle_id, source_app_name, content_hash, encrypted_payload, image_original_path, image_thumbnail_path, is_pinned, preview_text, deleted_at)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NULL);
            """
            var statement: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else { return }
            defer { sqlite3_finalize(statement) }
            bindText(statement, 1, id)
            bindText(statement, 2, type.rawValue)
            sqlite3_bind_double(statement, 3, createdAt.timeIntervalSince1970)
            bindText(statement, 4, sourceBundleID)
            bindText(statement, 5, sourceAppName)
            bindText(statement, 6, hash)
            bindBlob(statement, 7, encryptedPayload ?? Data())
            bindNullableText(statement, 8, imageOriginalPath)
            bindNullableText(statement, 9, imageThumbnailPath)
            sqlite3_bind_int(statement, 10, isPinned ? 1 : 0)
            bindText(statement, 11, previewText)
            sqlite3_step(statement)
        }
    }

    func records(search: String = "", limit: Int = 200) -> [ClipboardRecord] {
        queue.sync {
            let trimmed = search.trimmingCharacters(in: .whitespacesAndNewlines)
            let hasSearch = !trimmed.isEmpty
            let sql = hasSearch
                ? """
                SELECT id, type, created_at, source_bundle_id, source_app_name, content_hash, encrypted_payload, image_original_path, image_thumbnail_path, is_pinned, preview_text, deleted_at
                FROM clipboard_records
                WHERE deleted_at IS NULL AND preview_text LIKE ?
                ORDER BY is_pinned DESC, created_at DESC
                LIMIT ?;
                """
                : """
                SELECT id, type, created_at, source_bundle_id, source_app_name, content_hash, encrypted_payload, image_original_path, image_thumbnail_path, is_pinned, preview_text, deleted_at
                FROM clipboard_records
                WHERE deleted_at IS NULL
                ORDER BY is_pinned DESC, created_at DESC
                LIMIT ?;
                """
            var statement: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else { return [] }
            defer { sqlite3_finalize(statement) }
            if hasSearch {
                bindText(statement, 1, "%\(trimmed)%")
                sqlite3_bind_int(statement, 2, Int32(limit))
            } else {
                sqlite3_bind_int(statement, 1, Int32(limit))
            }

            var items: [ClipboardRecord] = []
            while sqlite3_step(statement) == SQLITE_ROW {
                if let record = makeRecord(statement) {
                    items.append(record)
                }
            }
            return items
        }
    }

    func latestRecord() -> ClipboardRecord? {
        records(limit: 1).first
    }

    func visibleRecordCount() -> Int {
        queue.sync {
            let sql = "SELECT COUNT(*) FROM clipboard_records WHERE deleted_at IS NULL;"
            var statement: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else { return 0 }
            defer { sqlite3_finalize(statement) }
            guard sqlite3_step(statement) == SQLITE_ROW else { return 0 }
            return Int(sqlite3_column_int(statement, 0))
        }
    }

    func plainPayload(for record: ClipboardRecord) -> Data? {
        guard let payload = record.encryptedPayload else { return nil }
        return (try? encryption.decrypt(payload)) ?? payload
    }

    @discardableResult
    func refreshDuplicate(hash: String, since date: Date, sourceBundleID: String, sourceAppName: String) -> Bool {
        queue.sync {
            let selectSQL = """
            SELECT id FROM clipboard_records
            WHERE deleted_at IS NULL AND content_hash = ? AND created_at >= ?
            ORDER BY created_at DESC
            LIMIT 1;
            """
            var statement: OpaquePointer?
            guard sqlite3_prepare_v2(db, selectSQL, -1, &statement, nil) == SQLITE_OK else { return false }
            defer { sqlite3_finalize(statement) }
            bindText(statement, 1, hash)
            sqlite3_bind_double(statement, 2, date.timeIntervalSince1970)
            guard sqlite3_step(statement) == SQLITE_ROW, let id = columnText(statement, 0) else { return false }

            let updateSQL = """
            UPDATE clipboard_records
            SET created_at = ?, source_bundle_id = ?, source_app_name = ?
            WHERE id = ?;
            """
            var update: OpaquePointer?
            guard sqlite3_prepare_v2(db, updateSQL, -1, &update, nil) == SQLITE_OK else { return true }
            defer { sqlite3_finalize(update) }
            sqlite3_bind_double(update, 1, Date().timeIntervalSince1970)
            bindText(update, 2, sourceBundleID)
            bindText(update, 3, sourceAppName)
            bindText(update, 4, id)
            sqlite3_step(update)
            return true
        }
    }

    func togglePinned(id: String) {
        execute("UPDATE clipboard_records SET is_pinned = CASE is_pinned WHEN 1 THEN 0 ELSE 1 END WHERE id = ?;", bindings: [id])
    }

    func softDelete(id: String) {
        queue.sync {
            let sql = "UPDATE clipboard_records SET deleted_at = ? WHERE id = ?;"
            var statement: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else { return }
            defer { sqlite3_finalize(statement) }
            sqlite3_bind_double(statement, 1, Date().timeIntervalSince1970)
            bindText(statement, 2, id)
            sqlite3_step(statement)
        }
    }

    func clearAll() {
        queue.sync {
            sqlite3_exec(db, "DELETE FROM clipboard_records;", nil, nil, nil)
            sqlite3_exec(db, "VACUUM;", nil, nil, nil)
            try? FileManager.default.removeItem(at: AppPaths.imageDirectory)
            try? FileManager.default.removeItem(at: AppPaths.thumbnailDirectory)
            AppPaths.prepareDirectories()
        }
    }

    func cleanExpiredRecords(retentionDays: Int) {
        queue.sync {
            let cutoff = Date().addingTimeInterval(-Double(retentionDays) * 24 * 60 * 60)
            let selectSQL = """
            SELECT image_original_path, image_thumbnail_path
            FROM clipboard_records
            WHERE is_pinned = 0 AND created_at < ?;
            """
            var select: OpaquePointer?
            if sqlite3_prepare_v2(db, selectSQL, -1, &select, nil) == SQLITE_OK {
                sqlite3_bind_double(select, 1, cutoff.timeIntervalSince1970)
                while sqlite3_step(select) == SQLITE_ROW {
                    removeLocalFile(at: columnText(select, 0))
                    removeLocalFile(at: columnText(select, 1))
                }
            }
            sqlite3_finalize(select)

            let sql = "DELETE FROM clipboard_records WHERE is_pinned = 0 AND created_at < ?;"
            var statement: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else { return }
            defer { sqlite3_finalize(statement) }
            sqlite3_bind_double(statement, 1, cutoff.timeIntervalSince1970)
            sqlite3_step(statement)
        }
    }

    private func open() {
        sqlite3_open(databaseURL.path, &db)
    }

    private func migrate() {
        let sql = """
        CREATE TABLE IF NOT EXISTS clipboard_records (
            id TEXT PRIMARY KEY NOT NULL,
            type TEXT NOT NULL,
            created_at REAL NOT NULL,
            source_bundle_id TEXT NOT NULL,
            source_app_name TEXT NOT NULL,
            content_hash TEXT NOT NULL,
            encrypted_payload BLOB,
            image_original_path TEXT,
            image_thumbnail_path TEXT,
            is_pinned INTEGER NOT NULL DEFAULT 0,
            preview_text TEXT NOT NULL,
            deleted_at REAL
        );
        CREATE INDEX IF NOT EXISTS idx_clipboard_records_visible ON clipboard_records(deleted_at, is_pinned, created_at);
        CREATE INDEX IF NOT EXISTS idx_clipboard_records_hash ON clipboard_records(content_hash, created_at);
        """
        sqlite3_exec(db, sql, nil, nil, nil)
    }

    private func execute(_ sql: String, bindings: [String]) {
        queue.sync {
            var statement: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else { return }
            defer { sqlite3_finalize(statement) }
            for (index, value) in bindings.enumerated() {
                bindText(statement, Int32(index + 1), value)
            }
            sqlite3_step(statement)
        }
    }

    private func makeRecord(_ statement: OpaquePointer?) -> ClipboardRecord? {
        guard
            let id = columnText(statement, 0),
            let typeRaw = columnText(statement, 1),
            let type = ClipboardRecordType(rawValue: typeRaw),
            let sourceBundleID = columnText(statement, 3),
            let sourceAppName = columnText(statement, 4),
            let contentHash = columnText(statement, 5),
            let previewText = columnText(statement, 10)
        else { return nil }

        let payload = columnBlob(statement, 6)
        let deletedValue = sqlite3_column_type(statement, 11) == SQLITE_NULL ? nil : Date(timeIntervalSince1970: sqlite3_column_double(statement, 11))
        return ClipboardRecord(
            id: id,
            type: type,
            createdAt: Date(timeIntervalSince1970: sqlite3_column_double(statement, 2)),
            sourceBundleID: sourceBundleID,
            sourceAppName: sourceAppName,
            contentHash: contentHash,
            encryptedPayload: payload,
            imageOriginalPath: columnText(statement, 7),
            imageThumbnailPath: columnText(statement, 8),
            isPinned: sqlite3_column_int(statement, 9) == 1,
            previewText: previewText,
            deletedAt: deletedValue
        )
    }
}

private func removeLocalFile(at path: String?) {
    guard let path, !path.isEmpty else { return }
    try? FileManager.default.removeItem(atPath: path)
}

private func bindText(_ statement: OpaquePointer?, _ index: Int32, _ value: String) {
    sqlite3_bind_text(statement, index, value, -1, SQLITE_TRANSIENT)
}

private func bindNullableText(_ statement: OpaquePointer?, _ index: Int32, _ value: String?) {
    guard let value else {
        sqlite3_bind_null(statement, index)
        return
    }
    bindText(statement, index, value)
}

private func bindBlob(_ statement: OpaquePointer?, _ index: Int32, _ value: Data) {
    _ = value.withUnsafeBytes { buffer in
        sqlite3_bind_blob(statement, index, buffer.baseAddress, Int32(value.count), SQLITE_TRANSIENT)
    }
}

private func columnText(_ statement: OpaquePointer?, _ index: Int32) -> String? {
    guard let cString = sqlite3_column_text(statement, index) else { return nil }
    return String(cString: cString)
}

private func columnBlob(_ statement: OpaquePointer?, _ index: Int32) -> Data? {
    guard sqlite3_column_type(statement, index) != SQLITE_NULL else { return nil }
    guard let bytes = sqlite3_column_blob(statement, index) else { return Data() }
    let count = Int(sqlite3_column_bytes(statement, index))
    return Data(bytes: bytes, count: count)
}

private let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
