import Foundation

struct BackupRecord: Codable {
    let type: ClipboardRecordType
    let createdAt: Date
    let sourceBundleID: String
    let sourceAppName: String
    let isPinned: Bool
    let previewText: String
    let content: String
}

final class BackupService {
    static let shared = BackupService()
    private init() {}

    func exportJSON(records: [ClipboardRecord], store: ClipboardStore, to url: URL) throws {
        let items = records.compactMap { makeBackupRecord($0, store: store) }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        try encoder.encode(items).write(to: url, options: .atomic)
    }

    func exportTXT(records: [ClipboardRecord], store: ClipboardStore, to url: URL) throws {
        let lines = records.compactMap { record -> String? in
            guard record.type == .text,
                  let data = store.plainPayload(for: record),
                  let text = String(data: data, encoding: .utf8) else { return nil }
            return "[\(record.createdAt.formatted())] \(text)"
        }
        try lines.joined(separator: "\n\n").write(to: url, atomically: true, encoding: .utf8)
    }

    func importJSON(from url: URL, store: ClipboardStore, encrypted: Bool) throws {
        let data = try Data(contentsOf: url)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let items = try decoder.decode([BackupRecord].self, from: data)
        for item in items {
            if item.type == .image, let imageData = Data(base64Encoded: item.content) {
                let id = UUID().uuidString
                let imageURL = AppPaths.imageDirectory.appendingPathComponent("\(id).png")
                let thumbURL = AppPaths.thumbnailDirectory.appendingPathComponent("\(id).png")
                let fileData = encrypted ? ((try? EncryptionService.shared.encrypt(imageData)) ?? imageData) : imageData
                try? fileData.write(to: imageURL, options: .atomic)
                try? fileData.write(to: thumbURL, options: .atomic)
                store.insert(
                    type: .image,
                    plainPayload: imageData,
                    previewText: item.previewText,
                    sourceBundleID: item.sourceBundleID,
                    sourceAppName: item.sourceAppName,
                    imageOriginalPath: imageURL.path,
                    imageThumbnailPath: thumbURL.path,
                    encrypted: encrypted,
                    createdAt: item.createdAt,
                    isPinned: item.isPinned
                )
                continue
            }
            let payload = item.content.data(using: .utf8) ?? Data()
            store.insert(
                type: item.type,
                plainPayload: payload,
                previewText: item.previewText,
                sourceBundleID: item.sourceBundleID,
                sourceAppName: item.sourceAppName,
                encrypted: encrypted,
                createdAt: item.createdAt,
                isPinned: item.isPinned
            )
        }
    }

    private func makeBackupRecord(_ record: ClipboardRecord, store: ClipboardStore) -> BackupRecord? {
        let content: String
        switch record.type {
        case .text, .file:
            guard let data = store.plainPayload(for: record), let text = String(data: data, encoding: .utf8) else { return nil }
            content = text
        case .image:
            guard let path = record.imageOriginalPath,
                  let fileData = try? Data(contentsOf: URL(fileURLWithPath: path)) else { return nil }
            let imageData = (try? EncryptionService.shared.decrypt(fileData)) ?? fileData
            content = imageData.base64EncodedString()
        }
        return BackupRecord(
            type: record.type,
            createdAt: record.createdAt,
            sourceBundleID: record.sourceBundleID,
            sourceAppName: record.sourceAppName,
            isPinned: record.isPinned,
            previewText: record.previewText,
            content: content
        )
    }
}
