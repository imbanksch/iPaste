import Carbon
import Foundation

final class ShortcutManager {
    var onShowPanel: (() -> Void)?
    var onPasteLatest: (() -> Void)?

    private var showHotKeyRef: EventHotKeyRef?
    private var pasteHotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?

    @discardableResult
    func register(showPanel: GlobalShortcut, pasteLatest: GlobalShortcut) -> Bool {
        unregisterAll()
        installHandler()
        let showRegistered = register(shortcut: showPanel, id: 1, storage: &showHotKeyRef)
        let pasteRegistered = register(shortcut: pasteLatest, id: 2, storage: &pasteHotKeyRef)
        if !showRegistered || !pasteRegistered {
            unregisterAll()
            return false
        }
        return true
    }

    func unregisterAll() {
        if let showHotKeyRef { UnregisterEventHotKey(showHotKeyRef) }
        if let pasteHotKeyRef { UnregisterEventHotKey(pasteHotKeyRef) }
        showHotKeyRef = nil
        pasteHotKeyRef = nil
        if let handlerRef { RemoveEventHandler(handlerRef) }
        handlerRef = nil
    }

    private func register(shortcut: GlobalShortcut, id: UInt32, storage: inout EventHotKeyRef?) -> Bool {
        let hotKeyID = EventHotKeyID(signature: OSType("iPst".fourCharCode), id: id)
        let status = RegisterEventHotKey(shortcut.keyCode, shortcut.modifiers, hotKeyID, GetApplicationEventTarget(), 0, &storage)
        return status == noErr
    }

    private func installHandler() {
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let selfPointer = UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque())
        InstallEventHandler(GetApplicationEventTarget(), { _, event, userData in
            guard let event, let userData else { return noErr }
            var hotKeyID = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &hotKeyID)
            let manager = Unmanaged<ShortcutManager>.fromOpaque(userData).takeUnretainedValue()
            DispatchQueue.main.async {
                if hotKeyID.id == 1 {
                    manager.onShowPanel?()
                } else if hotKeyID.id == 2 {
                    manager.onPasteLatest?()
                }
            }
            return noErr
        }, 1, &eventType, selfPointer, &handlerRef)
    }
}

private extension String {
    var fourCharCode: FourCharCode {
        var result: FourCharCode = 0
        for scalar in unicodeScalars.prefix(4) {
            result = (result << 8) + FourCharCode(scalar.value)
        }
        return result
    }
}
