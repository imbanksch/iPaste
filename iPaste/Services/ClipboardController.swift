import AppKit
import Foundation

enum ClipboardFeedbackKind {
    case copied
    case pasted
    case warning
}

struct StorageUsageSummary: Equatable {
    var visibleRecordCount: Int = 0
    var diskUsageBytes: Int64 = 0

    var displayText: String {
        "本地已保存：\(visibleRecordCount) 条记录，占用 \(AppPaths.formattedByteCount(diskUsageBytes))"
    }
}

@MainActor
final class ClipboardController: ObservableObject {
    @Published var records: [ClipboardRecord] = []
    @Published var searchText: String = "" {
        didSet { reload() }
    }
    @Published var lastMessage: String?
    @Published var selectedRecordID: String?
    @Published var feedbackMessage: String?
    @Published var feedbackKind: ClipboardFeedbackKind = .copied
    @Published var storageUsage = StorageUsageSummary()

    let store: ClipboardStore
    let settings: AppSettingsStore
    private var clearFeedbackTask: Task<Void, Never>?

    init(store: ClipboardStore, settings: AppSettingsStore) {
        self.store = store
        self.settings = settings
    }

    func reload() {
        records = store.records(search: searchText)
    }

    func reloadStorageUsage() {
        storageUsage = StorageUsageSummary(
            visibleRecordCount: store.visibleRecordCount(),
            diskUsageBytes: AppPaths.directorySize()
        )
    }

    func copy(_ record: ClipboardRecord) {
        PasteboardWriter.shared.copy(record: record, store: store)
        showFeedback(recordID: record.id, message: "已复制到剪贴板", kind: .copied)
    }

    func paste(_ record: ClipboardRecord, targetApp: NSRunningApplication?, closePanel: @escaping () -> Void) {
        PasteboardWriter.shared.copy(record: record, store: store)
        showFeedback(recordID: record.id, message: "已复制，正在粘贴...", kind: .copied, autoClear: false)
        closePanel()
        PasteboardWriter.shared.pasteIntoTargetApp(targetApp) { [weak self] didPaste in
            Task { @MainActor in
                if didPaste {
                    self?.showFeedback(recordID: record.id, message: "已粘贴", kind: .pasted)
                } else {
                    self?.showFeedback(recordID: record.id, message: "已复制。请开启辅助功能权限后再自动粘贴。", kind: .warning)
                }
            }
        }
    }

    func pasteLatest() {
        guard let record = store.latestRecord() else { return }
        PasteboardWriter.shared.copy(record: record, store: store)
        if !PasteboardWriter.shared.pasteWithCommandVIfAuthorized() {
            showFeedback(recordID: record.id, message: "已复制。若要自动粘贴，请在系统设置中开启辅助功能权限。", kind: .warning)
        } else {
            showFeedback(recordID: record.id, message: "已粘贴", kind: .pasted)
        }
    }

    func pasteLatestAfterMenuCloses() {
        guard let record = store.latestRecord() else { return }
        PasteboardWriter.shared.copy(record: record, store: store)
        PasteboardWriter.shared.pasteWithCommandVAfterMenuCloses()
        showFeedback(recordID: record.id, message: "已复制最近一条；若未自动粘贴，请开启辅助功能权限。", kind: .copied)
    }

    func togglePinned(_ record: ClipboardRecord) {
        store.togglePinned(id: record.id)
        reload()
    }

    func delete(_ record: ClipboardRecord) {
        store.softDelete(id: record.id)
        reload()
        reloadStorageUsage()
    }

    func clearAll() {
        store.clearAll()
        reload()
        reloadStorageUsage()
    }

    func cleanExpired() {
        store.cleanExpiredRecords(retentionDays: settings.retentionDays)
        reload()
        reloadStorageUsage()
    }

    func resetFeedback() {
        clearFeedbackTask?.cancel()
        selectedRecordID = nil
        feedbackMessage = nil
        lastMessage = nil
    }

    private func showFeedback(recordID: String?, message: String, kind: ClipboardFeedbackKind, autoClear: Bool = true) {
        clearFeedbackTask?.cancel()
        selectedRecordID = recordID
        feedbackMessage = message
        feedbackKind = kind
        lastMessage = message

        guard autoClear else { return }
        clearFeedbackTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                self?.selectedRecordID = nil
                self?.feedbackMessage = nil
            }
        }
    }
}
