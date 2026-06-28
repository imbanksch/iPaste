import Carbon
import XCTest
@testable import iPaste

final class iPasteTests: XCTestCase {
    func testSHA256IsStable() {
        let data = Data("hello".utf8)
        XCTAssertEqual(Hashing.sha256Hex(data), Hashing.sha256Hex(data))
        XCTAssertEqual(Hashing.sha256Hex(data).count, 64)
    }

    func testDefaultSettings() {
        let suiteName = "com.local.ipaste.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let settings = AppSettingsStore(defaults: defaults)
        XCTAssertEqual(Int(settings.dedupeIntervalSeconds), 5)
        settings.dedupeIntervalSeconds = 86_400
        XCTAssertEqual(Int(settings.dedupeIntervalSeconds), 86_400)
        XCTAssertEqual(settings.maxTextBytes, 50 * 1024)
        XCTAssertEqual(settings.retentionDays, 7)
        XCTAssertFalse(settings.encryptionEnabled)
        XCTAssertTrue(settings.blacklistedBundleIDs.contains("com.apple.keychainaccess"))
        XCTAssertEqual(settings.showPanelShortcut, .showPanelDefault)
        XCTAssertEqual(settings.pasteLatestShortcut, .pasteLatestDefault)
    }

    func testShortcutEncodingAndDuplicateValidation() {
        let shortcut = GlobalShortcutCodec.make(keyCode: 9, modifiers: UInt32(optionKey | shiftKey))
        let encoded = GlobalShortcutCodec.encode(shortcut)
        XCTAssertEqual(GlobalShortcutCodec.decode(encoded, fallback: .showPanelDefault), shortcut)
        XCTAssertTrue(shortcut.conflicts(with: GlobalShortcut(keyCode: 9, modifiers: UInt32(optionKey | shiftKey), displayName: "任意显示名")))
        XCTAssertFalse(shortcut.conflicts(with: .showPanelDefault))
    }

    func testRestoreDefaultShortcuts() {
        let suiteName = "com.local.ipaste.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let settings = AppSettingsStore(defaults: defaults)
        settings.showPanelShortcut = GlobalShortcutCodec.make(keyCode: 11, modifiers: UInt32(cmdKey | optionKey))
        settings.pasteLatestShortcut = GlobalShortcutCodec.make(keyCode: 45, modifiers: UInt32(controlKey | optionKey))
        settings.restoreDefaultShortcuts()
        XCTAssertEqual(settings.showPanelShortcut, .showPanelDefault)
        XCTAssertEqual(settings.pasteLatestShortcut, .pasteLatestDefault)
    }

    func testDuplicateRefreshMovesRecordWithoutPinning() {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("ipaste-test-\(UUID().uuidString).sqlite")
        defer { try? FileManager.default.removeItem(at: url) }
        let store = ClipboardStore(databaseURL: url)
        let data = Data("重复内容".utf8)
        let oldDate = Date().addingTimeInterval(-60)
        store.insert(
            type: .text,
            plainPayload: data,
            previewText: "重复内容",
            sourceBundleID: "test.old",
            sourceAppName: "Old",
            encrypted: false,
            createdAt: oldDate,
            isPinned: false
        )

        let refreshed = store.refreshDuplicate(
            hash: Hashing.sha256Hex(data),
            since: Date().addingTimeInterval(-86_400),
            sourceBundleID: "test.new",
            sourceAppName: "New"
        )

        let records = store.records()
        XCTAssertTrue(refreshed)
        XCTAssertEqual(records.count, 1)
        XCTAssertFalse(records[0].isPinned)
        XCTAssertEqual(records[0].sourceBundleID, "test.new")
        XCTAssertGreaterThan(records[0].createdAt.timeIntervalSince1970, oldDate.timeIntervalSince1970)
    }
}
