import AppKit
import ApplicationServices
import Foundation

final class PasteboardWriter {
    static let shared = PasteboardWriter()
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

    func pasteWithCommandVIfAuthorized(promptForPermission: Bool = true) -> Bool {
        let options = [
            kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: promptForPermission
        ] as CFDictionary
        guard AXIsProcessTrustedWithOptions(options) else { return false }

        let source = CGEventSource(stateID: .hidSystemState)
        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: 0x09, keyDown: true)
        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: 0x09, keyDown: false)
        keyDown?.flags = .maskCommand
        keyUp?.flags = .maskCommand
        keyDown?.post(tap: .cghidEventTap)
        keyUp?.post(tap: .cghidEventTap)
        return true
    }

    func pasteWithCommandVAfterMenuCloses(promptForPermission: Bool = true) {
        // 菜单栏右键菜单会短暂抢占焦点，延迟一下再模拟 Cmd+V，避免事件发给菜单本身。
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            _ = self.pasteWithCommandVIfAuthorized(promptForPermission: promptForPermission)
        }
    }

    func pasteIntoTargetApp(_ app: NSRunningApplication?, promptForPermission: Bool = true, delay: TimeInterval = 0.35, completion: @escaping (Bool) -> Void) {
        let options = [
            kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: promptForPermission
        ] as CFDictionary
        guard AXIsProcessTrustedWithOptions(options) else {
            completion(false)
            return
        }

        if let app, !app.isTerminated {
            if #available(macOS 14.0, *) {
                app.activate()
            } else {
                app.activate(options: [.activateIgnoringOtherApps])
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            completion(self.pasteWithCommandVIfAuthorized(promptForPermission: false))
        }
    }
}
