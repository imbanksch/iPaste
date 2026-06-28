import AppKit
import Foundation
import UniformTypeIdentifiers

final class PasteboardMonitor {
    private let pasteboard = NSPasteboard.general
    private let store: ClipboardStore
    private let settings: AppSettingsStore
    private var timer: Timer?
    private var lastChangeCount: Int

    init(store: ClipboardStore, settings: AppSettingsStore) {
        self.store = store
        self.settings = settings
        self.lastChangeCount = pasteboard.changeCount
    }

    func start() {
        stop()
        timer = Timer.scheduledTimer(withTimeInterval: 0.9, repeats: true) { [weak self] _ in
            self?.tick()
        }
        RunLoop.main.add(timer!, forMode: .common)
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func tick() {
        guard settings.isMonitoringEnabled else { return }
        guard pasteboard.changeCount != lastChangeCount else { return }
        lastChangeCount = pasteboard.changeCount

        let source = FrontmostApp.current()
        if settings.blacklistedBundleIDs.contains(source.bundleID) {
            return
        }

        if captureFiles(source: source) { return }
        if captureImage(source: source) { return }
        captureText(source: source)
    }

    @discardableResult
    private func captureText(source: FrontmostApp) -> Bool {
        guard let text = pasteboard.string(forType: .string) else { return false }
        if settings.ignoreWhitespaceOnly && text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return false }
        guard let data = text.data(using: .utf8), data.count <= settings.maxTextBytes else { return false }
        guard !refreshDuplicateIfNeeded(data: data, source: source) else { return true }
        store.insert(
            type: .text,
            plainPayload: data,
            previewText: text.oneLinePreview(limit: 160),
            sourceBundleID: source.bundleID,
            sourceAppName: source.name,
            encrypted: settings.encryptionEnabled
        )
        return true
    }

    @discardableResult
    private func captureFiles(source: FrontmostApp) -> Bool {
        guard let objects = pasteboard.readObjects(forClasses: [NSURL.self], options: nil), !objects.isEmpty else {
            return false
        }
        let urls = objects.compactMap { object -> URL? in
            if let url = object as? URL { return url }
            if let nsURL = object as? NSURL { return nsURL as URL }
            return nil
        }
        guard !urls.isEmpty else { return false }
        let paths = urls.map(\.path).joined(separator: "\n")
        guard let data = paths.data(using: .utf8) else { return false }
        guard !refreshDuplicateIfNeeded(data: data, source: source) else { return true }
        let preview = urls.count == 1 ? urls[0].lastPathComponent : "\(urls.count) 个文件/文件夹"
        store.insert(
            type: .file,
            plainPayload: data,
            previewText: preview,
            sourceBundleID: source.bundleID,
            sourceAppName: source.name,
            encrypted: settings.encryptionEnabled
        )
        return true
    }

    @discardableResult
    private func captureImage(source: FrontmostApp) -> Bool {
        guard let image = NSImage(pasteboard: pasteboard) else { return false }
        guard let pngData = image.pngData() else { return false }
        guard !refreshDuplicateIfNeeded(data: pngData, source: source) else { return true }

        let id = UUID().uuidString
        let imageURL = AppPaths.imageDirectory.appendingPathComponent("\(id).png")
        let thumbURL = AppPaths.thumbnailDirectory.appendingPathComponent("\(id).png")
        let thumbData = image.thumbnail(maxPixel: 220).pngData()
        let fileData = settings.encryptionEnabled ? ((try? EncryptionService.shared.encrypt(pngData)) ?? pngData) : pngData
        let thumbFileData = settings.encryptionEnabled ? ((try? EncryptionService.shared.encrypt(thumbData ?? pngData)) ?? (thumbData ?? pngData)) : (thumbData ?? pngData)
        try? fileData.write(to: imageURL, options: .atomic)
        try? thumbFileData.write(to: thumbURL, options: .atomic)

        store.insert(
            type: .image,
            plainPayload: pngData,
            previewText: "图片 \(Int(image.size.width))×\(Int(image.size.height))",
            sourceBundleID: source.bundleID,
            sourceAppName: source.name,
            imageOriginalPath: imageURL.path,
            imageThumbnailPath: thumbURL.path,
            encrypted: settings.encryptionEnabled
        )
        return true
    }

    private func refreshDuplicateIfNeeded(data: Data, source: FrontmostApp) -> Bool {
        let hash = Hashing.sha256Hex(data)
        let cutoff = Date().addingTimeInterval(-settings.dedupeIntervalSeconds)
        return store.refreshDuplicate(hash: hash, since: cutoff, sourceBundleID: source.bundleID, sourceAppName: source.name)
    }
}

struct FrontmostApp {
    let bundleID: String
    let name: String

    static func current() -> FrontmostApp {
        // 黑名单只能基于剪贴板变化瞬间的前台 App 判断，macOS 不提供可靠的剪贴来源字段。
        let app = NSWorkspace.shared.frontmostApplication
        return FrontmostApp(
            bundleID: app?.bundleIdentifier ?? "unknown",
            name: app?.localizedName ?? "未知应用"
        )
    }
}

private extension String {
    func oneLinePreview(limit: Int) -> String {
        let clean = replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if clean.count <= limit { return clean }
        return String(clean.prefix(limit)) + "..."
    }
}

private extension NSImage {
    func pngData() -> Data? {
        guard let tiff = tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff) else { return nil }
        return bitmap.representation(using: .png, properties: [:])
    }

    func thumbnail(maxPixel: CGFloat) -> NSImage {
        let ratio = min(maxPixel / max(size.width, 1), maxPixel / max(size.height, 1), 1)
        let targetSize = NSSize(width: size.width * ratio, height: size.height * ratio)
        let image = NSImage(size: targetSize)
        image.lockFocus()
        draw(in: NSRect(origin: .zero, size: targetSize), from: .zero, operation: .copy, fraction: 1)
        image.unlockFocus()
        return image
    }
}
