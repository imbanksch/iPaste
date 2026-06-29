import AppKit
import Carbon
import SwiftUI
import UniformTypeIdentifiers

struct GeneralSettingsView: View {
    @ObservedObject var settings: AppSettingsStore
    let onShortcutsChanged: () -> Bool
    @State private var launchMessage = ""
    @State private var shortcutMessage = ""
    @State private var recordingTarget: ShortcutTarget?
    @State private var eventMonitor: Any?

    var body: some View {
        Form {
            Section("运行") {
                Toggle("启用剪贴板监听", isOn: $settings.isMonitoringEnabled)
                Toggle("开机自启", isOn: Binding(
                    get: { settings.launchAtLoginEnabled },
                    set: { value in
                        settings.launchAtLoginEnabled = value
                        do {
                            try LaunchAtLoginService.setEnabled(value)
                            launchMessage = value ? "已尝试启用开机自启" : "已关闭开机自启"
                        } catch {
                            launchMessage = "开机自启设置失败：\(error.localizedDescription)"
                        }
                    }
                ))
                if !launchMessage.isEmpty {
                    Text(launchMessage).font(.caption).foregroundStyle(.secondary)
                }
            }
            Section("快捷键") {
                ShortcutRecorderRow(
                    title: "打开面板",
                    shortcut: settings.showPanelShortcut,
                    isRecording: recordingTarget == .showPanel
                ) {
                    startRecording(.showPanel)
                }
                ShortcutRecorderRow(
                    title: "粘贴最近一条",
                    shortcut: settings.pasteLatestShortcut,
                    isRecording: recordingTarget == .pasteLatest
                ) {
                    startRecording(.pasteLatest)
                }
                Button("恢复默认快捷键") {
                    restoreDefaultShortcuts()
                }
                if !shortcutMessage.isEmpty {
                    Text(shortcutMessage).font(.caption).foregroundStyle(.secondary)
                }
                Text("自动粘贴需要系统辅助功能权限；未授权时会降级为只复制到剪贴板。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section("外观") {
                Picker("显示模式", selection: $settings.appearanceMode) {
                    Text("跟随系统").tag("system")
                    Text("浅色").tag("light")
                    Text("深色").tag("dark")
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("常规设置")
        .padding()
        .onDisappear {
            stopRecording()
        }
    }

    private func startRecording(_ target: ShortcutTarget) {
        stopRecording()
        recordingTarget = target
        shortcutMessage = "请按下新的组合键；按 Esc 取消。"
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            handleRecordedEvent(event, target: target)
            return nil
        }
    }

    private func handleRecordedEvent(_ event: NSEvent, target: ShortcutTarget) {
        if event.keyCode == UInt16(kVK_Escape) {
            stopRecording()
            shortcutMessage = "已取消录制快捷键。"
            return
        }

        let modifiers = carbonModifiers(from: event.modifierFlags)
        guard modifiers != 0 else {
            shortcutMessage = "快捷键至少需要包含 ⌘、⌥、⌃、⇧ 中的一个修饰键。"
            return
        }

        let newShortcut = GlobalShortcutCodec.make(keyCode: UInt32(event.keyCode), modifiers: modifiers)
        let oldShowShortcut = settings.showPanelShortcut
        let oldPasteShortcut = settings.pasteLatestShortcut

        switch target {
        case .showPanel:
            guard !newShortcut.conflicts(with: settings.pasteLatestShortcut) else {
                shortcutMessage = "两个快捷键不能重复。"
                return
            }
            settings.showPanelShortcut = newShortcut
        case .pasteLatest:
            guard !newShortcut.conflicts(with: settings.showPanelShortcut) else {
                shortcutMessage = "两个快捷键不能重复。"
                return
            }
            settings.pasteLatestShortcut = newShortcut
        }

        if onShortcutsChanged() {
            stopRecording()
            shortcutMessage = "快捷键已保存：\(newShortcut.displayName)"
        } else {
            settings.showPanelShortcut = oldShowShortcut
            settings.pasteLatestShortcut = oldPasteShortcut
            _ = onShortcutsChanged()
            stopRecording()
            shortcutMessage = "快捷键注册失败，可能已被系统或其他应用占用，已恢复旧设置。"
        }
    }

    private func restoreDefaultShortcuts() {
        stopRecording()
        let oldShowShortcut = settings.showPanelShortcut
        let oldPasteShortcut = settings.pasteLatestShortcut
        settings.restoreDefaultShortcuts()
        if onShortcutsChanged() {
            shortcutMessage = "已恢复默认快捷键。"
        } else {
            settings.showPanelShortcut = oldShowShortcut
            settings.pasteLatestShortcut = oldPasteShortcut
            _ = onShortcutsChanged()
            shortcutMessage = "默认快捷键注册失败，已恢复原设置。"
        }
    }

    private func stopRecording() {
        if let eventMonitor {
            NSEvent.removeMonitor(eventMonitor)
        }
        eventMonitor = nil
        recordingTarget = nil
    }

    private func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        var modifiers: UInt32 = 0
        let deviceFlags = flags.intersection(.deviceIndependentFlagsMask)
        if deviceFlags.contains(.command) { modifiers |= UInt32(cmdKey) }
        if deviceFlags.contains(.control) { modifiers |= UInt32(controlKey) }
        if deviceFlags.contains(.option) { modifiers |= UInt32(optionKey) }
        if deviceFlags.contains(.shift) { modifiers |= UInt32(shiftKey) }
        return modifiers
    }
}

private enum ShortcutTarget {
    case showPanel
    case pasteLatest
}

private struct ShortcutRecorderRow: View {
    let title: String
    let shortcut: GlobalShortcut
    let isRecording: Bool
    let onRecord: () -> Void

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            Text(isRecording ? "录制中..." : shortcut.displayName)
                .font(.system(.body, design: .monospaced))
                .foregroundStyle(isRecording ? .orange : .secondary)
            Button(isRecording ? "按键中" : "录制") {
                onRecord()
            }
            .disabled(isRecording)
        }
    }
}

struct FilterSettingsView: View {
    @ObservedObject var settings: AppSettingsStore
    @State private var blacklistText = ""

    var body: some View {
        Form {
            Section("去重与长度") {
                Picker("重复去重时长", selection: $settings.dedupeIntervalSeconds) {
                    Text("5 秒").tag(5.0)
                    Text("30 秒").tag(30.0)
                    Text("5 分钟").tag(300.0)
                    Text("30 分钟").tag(1_800.0)
                    Text("1 小时").tag(3_600.0)
                    Text("12 小时").tag(43_200.0)
                    Text("24 小时").tag(86_400.0)
                }
                Text("重复内容不会新增记录，只会刷新到普通记录顶部；这不是永久置顶。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Stepper("文本最大长度：\(settings.maxTextBytes / 1024) KB", value: $settings.maxTextBytes, in: 1 * 1024...1024 * 1024, step: 1024)
                Toggle("过滤空白文本", isOn: $settings.ignoreWhitespaceOnly)
            }
            Section("应用黑名单") {
                TextEditor(text: $blacklistText)
                    .font(.system(.body, design: .monospaced))
                    .frame(minHeight: 180)
                    .onAppear { blacklistText = settings.blacklistedBundleIDs.joined(separator: "\n") }
                Button("保存黑名单") {
                    settings.blacklistedBundleIDs = blacklistText
                        .split(separator: "\n")
                        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                        .filter { !$0.isEmpty }
                }
                Text("黑名单依据剪贴板变化瞬间的前台应用判断，适合屏蔽密码管理器等敏感软件。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .navigationTitle("过滤规则")
        .padding()
    }
}

struct DataManagementView: View {
    @ObservedObject var controller: ClipboardController
    @ObservedObject var settings: AppSettingsStore
    @State private var showClearConfirm = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Form {
                Section("自动清理") {
                    Toggle("自动清理过期记录", isOn: $settings.autoCleanupEnabled)
                    Picker("保留周期", selection: $settings.retentionDays) {
                        Text("7 天").tag(7)
                        Text("30 天").tag(30)
                        Text("90 天").tag(90)
                    }
                    Text("开启后，iPaste 启动时会删除超过保留周期的普通记录，置顶记录不会被自动删除。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Button("立即清理过期记录") { controller.cleanExpired() }
                }
                Section("本地占用") {
                    Text(controller.storageUsage.displayText)
                    Text("统计范围为本机 Application Support 中的 iPaste 数据目录，包括数据库、图片原图、缩略图和其他本地文件。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Section("本地加密") {
                    Toggle("启用 AES 本地加密", isOn: $settings.encryptionEnabled)
                    Text("默认关闭以减少钥匙串弹窗。开启后密钥仅保存在本机 Keychain；切换开关只影响后续新增记录，既有记录不会自动重写。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Section("存储位置") {
                    Text(AppPaths.supportDirectory.path)
                        .textSelection(.enabled)
                    Button("在 Finder 中显示") {
                        NSWorkspace.shared.activateFileViewerSelecting([AppPaths.supportDirectory])
                    }
                }
                Section("危险操作") {
                    Button("清空全部历史", role: .destructive) { showClearConfirm = true }
                }
            }
            List(controller.records) { record in
                HStack {
                    Text(record.previewText)
                    Spacer()
                    Text(record.createdAt.formatted(date: .abbreviated, time: .shortened))
                        .foregroundStyle(.secondary)
                    Button("删除") { controller.delete(record) }
                }
            }
        }
        .padding()
        .navigationTitle("数据管理")
        .onAppear {
            controller.reload()
            controller.reloadStorageUsage()
        }
        .confirmationDialog("确认清空全部剪贴历史？", isPresented: $showClearConfirm) {
            Button("清空全部历史", role: .destructive) { controller.clearAll() }
            Button("取消", role: .cancel) {}
        }
    }
}

struct BackupView: View {
    @ObservedObject var controller: ClipboardController
    @ObservedObject var settings: AppSettingsStore
    @State private var message = ""
    @State private var confirmJSONExport = false

    var body: some View {
        Form {
            Section("导出") {
                Button("导出 JSON 备份") { confirmJSONExport = true }
                Button("导出 TXT 文本") { exportTXT() }
                Text("导出文件默认是本地明文文件，请自行保存到可信位置。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section("导入") {
                Button("从 JSON 导入") { importJSON() }
            }
            if !message.isEmpty {
                Section("结果") {
                    Text(message)
                }
            }
        }
        .formStyle(.grouped)
        .padding()
        .navigationTitle("备份")
        .confirmationDialog("导出的 JSON 是明文文件，请确认只保存到本机可信位置。", isPresented: $confirmJSONExport) {
            Button("继续导出") { exportJSON() }
            Button("取消", role: .cancel) {}
        }
    }

    private func exportJSON() {
        guard let url = savePanel(name: "iPaste-Backup.json", types: ["json"]) else { return }
        do {
            try BackupService.shared.exportJSON(records: controller.records, store: controller.store, to: url)
            message = "JSON 已导出：\(url.path)"
        } catch {
            message = "导出失败：\(error.localizedDescription)"
        }
    }

    private func exportTXT() {
        guard let url = savePanel(name: "iPaste-Text.txt", types: ["txt"]) else { return }
        do {
            try BackupService.shared.exportTXT(records: controller.records, store: controller.store, to: url)
            message = "TXT 已导出：\(url.path)"
        } catch {
            message = "导出失败：\(error.localizedDescription)"
        }
    }

    private func importJSON() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try BackupService.shared.importJSON(from: url, store: controller.store, encrypted: settings.encryptionEnabled)
            controller.reload()
            controller.reloadStorageUsage()
            message = "导入完成"
        } catch {
            message = "导入失败：\(error.localizedDescription)"
        }
    }

    private func savePanel(name: String, types: [String]) -> URL? {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = name
        if let first = types.first {
            panel.allowedContentTypes = [UTType(filenameExtension: first) ?? .data]
        }
        return panel.runModal() == .OK ? panel.url : nil
    }
}

struct AboutView: View {
    var body: some View {
        Form {
            Section("iPaste") {
                LabeledContent("版本", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "未知")
                Text("纯本地离线剪贴板历史记录工具，仅供本人和亲友小范围自用。")
            }
            Section("权限说明") {
                Text("基础复制监听不需要联网。自动粘贴最近一条需要辅助功能权限：系统设置 -> 隐私与安全性 -> 辅助功能 -> 启用 iPaste。")
            }
            Section("离线限制") {
                Text("本应用不包含 URLSession、云同步、远程自动更新、埋点统计或任何网络请求逻辑。所有数据只保存在本机磁盘。")
            }
            Section("免责提示") {
                Text("请勿商用分发。剪贴板可能包含隐私内容，请妥善保管本机和导出的备份文件。")
            }
        }
        .formStyle(.grouped)
        .padding()
        .navigationTitle("关于")
    }
}
