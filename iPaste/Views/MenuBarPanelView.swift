import SwiftUI

struct MenuBarPanelView: View {
    @ObservedObject var controller: ClipboardController
    let targetApp: NSRunningApplication?
    let onClosePanel: () -> Void
    let onOpenSettings: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            search
            ZStack(alignment: .bottom) {
                list
                toast
            }
            Divider()
            footer
        }
        .frame(minWidth: 420, minHeight: 560)
        .onAppear { controller.reload() }
    }

    private var header: some View {
        HStack {
            Label("iPaste", systemImage: "doc.on.clipboard")
                .font(.headline)
            Spacer()
            Button(action: onOpenSettings) {
                Image(systemName: "gearshape")
            }
            .buttonStyle(.borderless)
            .help("打开设置")
        }
        .padding(12)
    }

    private var search: some View {
        TextField("搜索剪贴历史", text: $controller.searchText)
            .textFieldStyle(.roundedBorder)
            .padding(12)
    }

    private var list: some View {
        List(controller.records) { record in
            RecordRow(
                record: record,
                isSelected: controller.selectedRecordID == record.id,
                feedbackKind: controller.feedbackKind,
                onPaste: { controller.paste(record, targetApp: targetApp, closePanel: onClosePanel) }
            )
                .contentShape(Rectangle())
                .onTapGesture(count: 2) {
                    controller.paste(record, targetApp: targetApp, closePanel: onClosePanel)
                }
                .onTapGesture(count: 1) {
                    controller.copy(record)
                }
                .contextMenu {
                    Button(record.isPinned ? "取消置顶" : "置顶") { controller.togglePinned(record) }
                    Button("复制") { controller.copy(record) }
                    Button("复制并粘贴") { controller.paste(record, targetApp: targetApp, closePanel: onClosePanel) }
                    Button("查看详情") { RecordDetailWindow.show(record: record, store: controller.store) }
                    Divider()
                    Button("删除", role: .destructive) { controller.delete(record) }
                    Button("打开设置") { onOpenSettings() }
                }
        }
        .listStyle(.plain)
    }

    @ViewBuilder private var toast: some View {
        if let message = controller.feedbackMessage {
            HStack(spacing: 8) {
                Image(systemName: toastIcon)
                Text(message)
                    .lineLimit(1)
            }
            .font(.callout)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(toastColor.opacity(0.35), lineWidth: 1)
            )
            .padding(.bottom, 10)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    private var toastIcon: String {
        switch controller.feedbackKind {
        case .copied: return "doc.on.doc"
        case .pasted: return "checkmark.circle.fill"
        case .warning: return "exclamationmark.triangle.fill"
        }
    }

    private var toastColor: Color {
        switch controller.feedbackKind {
        case .copied: return .blue
        case .pasted: return .green
        case .warning: return .orange
        }
    }

    private var footer: some View {
        HStack {
            Text(controller.lastMessage ?? "点击条目复制，右侧按钮粘贴")
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer()
            Button("最近一条") {
                controller.pasteLatest()
            }
            .controlSize(.small)
        }
        .font(.caption)
        .padding(12)
    }
}

private struct RecordRow: View {
    let record: ClipboardRecord
    let isSelected: Bool
    let feedbackKind: ClipboardFeedbackKind
    let onPaste: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            icon
                .frame(width: 28, height: 28)
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(record.previewText.isEmpty ? "(空内容)" : record.previewText)
                        .lineLimit(2)
                    if record.isPinned {
                        Image(systemName: "pin.fill")
                            .foregroundStyle(.orange)
                    }
                }
                Text("\(record.type.displayName) · \(record.sourceAppName) · \(record.createdAt.formatted(date: .omitted, time: .shortened))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if isSelected {
                Image(systemName: selectedIcon)
                    .foregroundStyle(selectedColor)
                    .font(.system(size: 15, weight: .semibold))
            }
            Button(action: onPaste) {
                Image(systemName: "arrow.turn.down.left")
                    .font(.system(size: 14, weight: .semibold))
            }
            .buttonStyle(.borderless)
            .help("复制并粘贴")
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 6)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(isSelected ? selectedColor.opacity(0.14) : Color.clear)
        )
        .animation(.easeInOut(duration: 0.15), value: isSelected)
    }

    private var selectedIcon: String {
        switch feedbackKind {
        case .copied: return "doc.on.doc.fill"
        case .pasted: return "checkmark.circle.fill"
        case .warning: return "exclamationmark.triangle.fill"
        }
    }

    private var selectedColor: Color {
        switch feedbackKind {
        case .copied: return .blue
        case .pasted: return .green
        case .warning: return .orange
        }
    }

    @ViewBuilder private var icon: some View {
        switch record.type {
        case .text:
            Image(systemName: "text.alignleft")
        case .file:
            Image(systemName: "folder")
        case .image:
            if let path = record.imageThumbnailPath, let image = thumbnail(path: path) {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFill()
                    .clipShape(RoundedRectangle(cornerRadius: 4))
            } else {
                Image(systemName: "photo")
            }
        }
    }

    private func thumbnail(path: String) -> NSImage? {
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: path)) else { return nil }
        let plain = (try? EncryptionService.shared.decrypt(data)) ?? data
        return NSImage(data: plain)
    }
}
