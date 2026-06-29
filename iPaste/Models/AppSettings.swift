import Foundation
import SwiftUI

final class AppSettingsStore: ObservableObject {
    static let shared = AppSettingsStore()

    @Published var isMonitoringEnabled: Bool { didSet { defaults.set(isMonitoringEnabled, forKey: Keys.isMonitoringEnabled) } }
    @Published var dedupeIntervalSeconds: Double { didSet { defaults.set(dedupeIntervalSeconds, forKey: Keys.dedupeIntervalSeconds) } }
    @Published var maxTextBytes: Int { didSet { defaults.set(maxTextBytes, forKey: Keys.maxTextBytes) } }
    @Published var ignoreWhitespaceOnly: Bool { didSet { defaults.set(ignoreWhitespaceOnly, forKey: Keys.ignoreWhitespaceOnly) } }
    @Published var retentionDays: Int { didSet { defaults.set(retentionDays, forKey: Keys.retentionDays) } }
    @Published var autoCleanupEnabled: Bool { didSet { defaults.set(autoCleanupEnabled, forKey: Keys.autoCleanupEnabled) } }
    @Published var encryptionEnabled: Bool { didSet { defaults.set(encryptionEnabled, forKey: Keys.encryptionEnabled) } }
    @Published var launchAtLoginEnabled: Bool { didSet { defaults.set(launchAtLoginEnabled, forKey: Keys.launchAtLoginEnabled) } }
    @Published var showPanelShortcut: GlobalShortcut { didSet { defaults.set(GlobalShortcutCodec.encode(showPanelShortcut), forKey: Keys.showPanelShortcut) } }
    @Published var pasteLatestShortcut: GlobalShortcut { didSet { defaults.set(GlobalShortcutCodec.encode(pasteLatestShortcut), forKey: Keys.pasteLatestShortcut) } }
    @Published var appearanceMode: String { didSet { defaults.set(appearanceMode, forKey: Keys.appearanceMode) } }
    @Published private var blacklistedBundleIDsRaw: String { didSet { defaults.set(blacklistedBundleIDsRaw, forKey: Keys.blacklistedBundleIDs) } }

    private let defaults: UserDefaults

    private static let defaultBlacklist = [
        "com.1password.1password",
        "com.agilebits.onepassword7",
        "com.bitwarden.desktop",
        "com.apple.keychainaccess",
        "com.dashlane.dashlane",
        "com.lastpass.LastPass"
    ]

    var blacklistedBundleIDs: [String] {
        get {
            blacklistedBundleIDsRaw
                .split(separator: "\n")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
        }
        set {
            blacklistedBundleIDsRaw = newValue.joined(separator: "\n")
            objectWillChange.send()
        }
    }

    convenience init(defaults: UserDefaults) {
        self.init(defaults: defaults, migrateExistingDefault: true)
    }

    private convenience init() {
        self.init(defaults: .standard, migrateExistingDefault: true)
    }

    private init(defaults: UserDefaults, migrateExistingDefault: Bool) {
        self.defaults = defaults
        if !defaults.bool(forKey: Keys.encryptionDefaultOffMigrationDone) {
            defaults.set(false, forKey: Keys.encryptionEnabled)
            defaults.set(true, forKey: Keys.encryptionDefaultOffMigrationDone)
        }
        isMonitoringEnabled = defaults.object(forKey: Keys.isMonitoringEnabled) as? Bool ?? true
        dedupeIntervalSeconds = defaults.object(forKey: Keys.dedupeIntervalSeconds) as? Double ?? 5
        maxTextBytes = defaults.object(forKey: Keys.maxTextBytes) as? Int ?? 50 * 1024
        ignoreWhitespaceOnly = defaults.object(forKey: Keys.ignoreWhitespaceOnly) as? Bool ?? true
        retentionDays = defaults.object(forKey: Keys.retentionDays) as? Int ?? 7
        autoCleanupEnabled = defaults.object(forKey: Keys.autoCleanupEnabled) as? Bool ?? true
        encryptionEnabled = defaults.object(forKey: Keys.encryptionEnabled) as? Bool ?? false
        launchAtLoginEnabled = defaults.object(forKey: Keys.launchAtLoginEnabled) as? Bool ?? false
        showPanelShortcut = GlobalShortcutCodec.decode(defaults.string(forKey: Keys.showPanelShortcut) ?? "", fallback: .showPanelDefault)
        pasteLatestShortcut = GlobalShortcutCodec.decode(defaults.string(forKey: Keys.pasteLatestShortcut) ?? "", fallback: .pasteLatestDefault)
        appearanceMode = defaults.string(forKey: Keys.appearanceMode) ?? "system"
        blacklistedBundleIDsRaw = defaults.string(forKey: Keys.blacklistedBundleIDs) ?? Self.defaultBlacklist.joined(separator: "\n")
    }

    func restoreDefaultShortcuts() {
        showPanelShortcut = .showPanelDefault
        pasteLatestShortcut = .pasteLatestDefault
    }
}

private enum Keys {
    static let isMonitoringEnabled = "isMonitoringEnabled"
    static let dedupeIntervalSeconds = "dedupeIntervalSeconds"
    static let maxTextBytes = "maxTextBytes"
    static let ignoreWhitespaceOnly = "ignoreWhitespaceOnly"
    static let retentionDays = "retentionDays"
    static let autoCleanupEnabled = "autoCleanupEnabled"
    static let encryptionEnabled = "encryptionEnabled"
    static let encryptionDefaultOffMigrationDone = "encryptionDefaultOffMigrationDone"
    static let launchAtLoginEnabled = "launchAtLoginEnabled"
    static let showPanelShortcut = "showPanelShortcut"
    static let pasteLatestShortcut = "pasteLatestShortcut"
    static let appearanceMode = "appearanceMode"
    static let blacklistedBundleIDs = "blacklistedBundleIDs"
}
