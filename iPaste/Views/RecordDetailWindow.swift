import SwiftUI

enum RecordDetailWindow {
    private static var openWindows: [NSWindow] = []

    static func show(record: ClipboardRecord, store: ClipboardStore) {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 560, height: 420),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "剪贴详情"
        window.center()
        window.contentViewController = NSHostingController(rootView: RecordDetailView(record: record, store: store))
        window.makeKeyAndOrderFront(nil)
        openWindows.append(window)
        NSApp.activate(ignoringOtherApps: true)
    }
}

private struct RecordDetailView: View {
    let record: ClipboardRecord
    let store: ClipboardStore

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(record.previewText)
                .font(.title3)
                .lineLimit(3)
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 8) {
                GridRow { Text("类型").foregroundStyle(.secondary); Text(record.type.displayName) }
                GridRow { Text("时间").foregroundStyle(.secondary); Text(record.createdAt.formatted()) }
                GridRow { Text("来源").foregroundStyle(.secondary); Text("\(record.sourceAppName) (\(record.sourceBundleID))") }
                GridRow { Text("Hash").foregroundStyle(.secondary); Text(record.contentHash).textSelection(.enabled) }
            }
            Divider()
            content
            Spacer()
        }
        .padding(20)
    }

    @ViewBuilder private var content: some View {
        switch record.type {
        case .text, .file:
            ScrollView {
                Text(plainText())
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
        case .image:
            if let path = record.imageOriginalPath,
               let data = try? Data(contentsOf: URL(fileURLWithPath: path)),
               let image = NSImage(data: (try? EncryptionService.shared.decrypt(data)) ?? data) {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFit()
            } else {
                Text("图片文件不可用")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func plainText() -> String {
        guard let data = store.plainPayload(for: record) else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }
}
