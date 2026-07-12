import AppKit
import ApplicationServices
import Foundation

final class PasteboardWriter {
    static let shared = PasteboardWriter()
    private var didPromptForAccessibilityThisLaunch = false
    private init() {}

    func copy(record: ClipboardRecord, store: ClipboardStore) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        switch record.type {
        case .text:
            guard let data = store.plainPayload(for: record), let text = String(data: data, encoding: .utf8) else { return }
            pasteboard.setString(text, forType: .string)
        case .file:
            guard let data = store.plainPayload(for: record), let text = String(data: data, encoding: .utf8) else { return }
            let urls = text.split(separator: "\n").map { URL(fileURLWithPath: String($0)) }
            pasteboard.writeObjects(urls as [NSURL])
        case .image:
            guard let path = record.imageOriginalPath else { return }
            guard let encryptedData = try? Data(contentsOf: URL(fileURLWithPath: path)) else { return }
            let imageData = (try? EncryptionService.shared.decrypt(encryptedData)) ?? encryptedData
            guard let image = NSImage(data: imageData) else { return }
            pasteboard.writeObjects([image])
        }
    }

    func pasteWithCommandVIfAuthorized(
        promptForPermission: Bool = true,
        targetProcessID: pid_t? = nil
    ) -> Bool {
        guard isAccessibilityTrusted(promptIfNeeded: promptForPermission) else { return false }

        guard
            let source = CGEventSource(stateID: .hidSystemState),
            let keyDown = CGEvent(keyboardEventSource: source, virtualKey: 0x09, keyDown: true),
            let keyUp = CGEvent(keyboardEventSource: source, virtualKey: 0x09, keyDown: false)
        else {
            return false
        }

        keyDown.flags = .maskCommand
        keyUp.flags = .maskCommand
        if let targetProcessID {
            // 直接投递到原应用，避免菜单栏面板关闭和窗口焦点切换产生竞态。
            keyDown.postToPid(targetProcessID)
            keyUp.postToPid(targetProcessID)
        } else {
            keyDown.post(tap: .cghidEventTap)
            keyUp.post(tap: .cghidEventTap)
        }
        return true
    }

    private func isAccessibilityTrusted(promptIfNeeded: Bool) -> Bool {
        if AXIsProcessTrusted() { return true }
        guard promptIfNeeded, !didPromptForAccessibilityThisLaunch else { return false }

        // 无证书构建升级后，macOS 可能保留旧授权条目。每次启动最多请求一次，
        // 既让失效权限可见，也避免每次快速粘贴都重复弹窗。
        didPromptForAccessibilityThisLaunch = true
        let options = [
            kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true
        ] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    func pasteWithCommandVAfterMenuCloses(promptForPermission: Bool = true) {
        // 菜单栏右键菜单会短暂抢占焦点，延迟一下再模拟 Cmd+V，避免事件发给菜单本身。
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            _ = self.pasteWithCommandVIfAuthorized(promptForPermission: promptForPermission)
        }
    }

    func pasteIntoTargetApp(_ app: NSRunningApplication?, promptForPermission: Bool = true, delay: TimeInterval = 0.15, completion: @escaping (Bool) -> Void) {
        guard isAccessibilityTrusted(promptIfNeeded: promptForPermission) else {
            completion(false)
            return
        }

        guard let app, !app.isTerminated else {
            completion(false)
            return
        }
        app.activate(options: [.activateIgnoringOtherApps])

        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            completion(self.pasteWithCommandVIfAuthorized(
                promptForPermission: false,
                targetProcessID: app.processIdentifier
            ))
        }
    }
}
