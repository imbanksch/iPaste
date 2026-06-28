import Carbon
import Foundation

struct GlobalShortcut: Codable, Equatable {
    let keyCode: UInt32
    let modifiers: UInt32
    let displayName: String

    static let showPanelDefault = GlobalShortcut(
        keyCode: UInt32(kVK_Space),
        modifiers: UInt32(optionKey),
        displayName: "⌥ Space"
    )

    static let pasteLatestDefault = GlobalShortcut(
        keyCode: UInt32(kVK_ANSI_V),
        modifiers: UInt32(shiftKey | optionKey),
        displayName: "⇧ ⌥ V"
    )

    var isValid: Bool {
        modifiers != 0
    }

    func conflicts(with other: GlobalShortcut) -> Bool {
        keyCode == other.keyCode && modifiers == other.modifiers
    }
}

enum GlobalShortcutCodec {
    static func encode(_ shortcut: GlobalShortcut) -> String {
        guard let data = try? JSONEncoder().encode(shortcut) else { return "" }
        return data.base64EncodedString()
    }

    static func decode(_ value: String, fallback: GlobalShortcut) -> GlobalShortcut {
        guard let data = Data(base64Encoded: value),
              let shortcut = try? JSONDecoder().decode(GlobalShortcut.self, from: data),
              shortcut.isValid else {
            return fallback
        }
        return shortcut
    }

    static func displayName(keyCode: UInt32, modifiers: UInt32) -> String {
        let modifierText = [
            (cmdKey, "⌘"),
            (controlKey, "⌃"),
            (optionKey, "⌥"),
            (shiftKey, "⇧")
        ]
        .compactMap { bit, symbol in
            (modifiers & UInt32(bit)) != 0 ? symbol : nil
        }
        .joined(separator: " ")

        let keyText = keyName(for: keyCode)
        return modifierText.isEmpty ? keyText : "\(modifierText) \(keyText)"
    }

    static func make(keyCode: UInt32, modifiers: UInt32) -> GlobalShortcut {
        GlobalShortcut(
            keyCode: keyCode,
            modifiers: modifiers,
            displayName: displayName(keyCode: keyCode, modifiers: modifiers)
        )
    }

    static func keyName(for keyCode: UInt32) -> String {
        switch Int(keyCode) {
        case kVK_Space: return "Space"
        case kVK_Return: return "Return"
        case kVK_Escape: return "Esc"
        case kVK_Delete: return "Delete"
        case kVK_LeftArrow: return "←"
        case kVK_RightArrow: return "→"
        case kVK_UpArrow: return "↑"
        case kVK_DownArrow: return "↓"
        default:
            return ansiKeyNames[Int(keyCode)] ?? "Key \(keyCode)"
        }
    }

    private static let ansiKeyNames: [Int: String] = [
        kVK_ANSI_A: "A",
        kVK_ANSI_B: "B",
        kVK_ANSI_C: "C",
        kVK_ANSI_D: "D",
        kVK_ANSI_E: "E",
        kVK_ANSI_F: "F",
        kVK_ANSI_G: "G",
        kVK_ANSI_H: "H",
        kVK_ANSI_I: "I",
        kVK_ANSI_J: "J",
        kVK_ANSI_K: "K",
        kVK_ANSI_L: "L",
        kVK_ANSI_M: "M",
        kVK_ANSI_N: "N",
        kVK_ANSI_O: "O",
        kVK_ANSI_P: "P",
        kVK_ANSI_Q: "Q",
        kVK_ANSI_R: "R",
        kVK_ANSI_S: "S",
        kVK_ANSI_T: "T",
        kVK_ANSI_U: "U",
        kVK_ANSI_V: "V",
        kVK_ANSI_W: "W",
        kVK_ANSI_X: "X",
        kVK_ANSI_Y: "Y",
        kVK_ANSI_Z: "Z",
        kVK_ANSI_0: "0",
        kVK_ANSI_1: "1",
        kVK_ANSI_2: "2",
        kVK_ANSI_3: "3",
        kVK_ANSI_4: "4",
        kVK_ANSI_5: "5",
        kVK_ANSI_6: "6",
        kVK_ANSI_7: "7",
        kVK_ANSI_8: "8",
        kVK_ANSI_9: "9"
    ]
}
