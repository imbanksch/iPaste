import Foundation

enum ClipboardRecordType: String, Codable, CaseIterable {
    case text
    case image
    case file

    var displayName: String {
        switch self {
        case .text: return "文本"
        case .image: return "图片"
        case .file: return "文件"
        }
    }
}

struct ClipboardRecord: Identifiable, Codable, Hashable {
    let id: String
    let type: ClipboardRecordType
    let createdAt: Date
    let sourceBundleID: String
    let sourceAppName: String
    let contentHash: String
    let encryptedPayload: Data?
    let imageOriginalPath: String?
    let imageThumbnailPath: String?
    var isPinned: Bool
    let previewText: String
    let deletedAt: Date?
}

