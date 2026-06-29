import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var statusItem: NSStatusItem?
    private var popover: NSPopover?
    private var settingsWindow: NSWindow?
    private weak var lastTargetApp: NSRunningApplication?

    private let settings = AppSettingsStore.shared
    private let store = ClipboardStore.shared
    private lazy var controller = ClipboardController(store: store, settings: settings)
    private lazy var monitor = PasteboardMonitor(store: store, settings: settings)
    private lazy var shortcutManager = ShortcutManager()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        AppPaths.prepareDirectories()
        configureStatusItem()
        configureShortcuts()
        controller.reload()
        monitor.start()
        if settings.autoCleanupEnabled {
            store.cleanExpiredRecords(retentionDays: settings.retentionDays)
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        monitor.stop()
        shortcutManager.unregisterAll()
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        sender.orderOut(nil)
        return false
    }

    @objc private func handleStatusItemClick(_ sender: NSStatusBarButton) {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp {
            showStatusMenu()
        } else {
            togglePanel()
        }
    }

    @objc private func togglePanel() {
        guard let button = statusItem?.button else { return }
        if popover?.isShown == true {
            popover?.performClose(nil)
            return
        }

        lastTargetApp = currentTargetApp()
        controller.resetFeedback()
        controller.reload()
        let popover = NSPopover()
        popover.behavior = .transient
        popover.contentSize = NSSize(width: 420, height: 560)
        popover.contentViewController = NSHostingController(
            rootView: MenuBarPanelView(controller: controller, targetApp: lastTargetApp, onClosePanel: { [weak self] in
                self?.popover?.performClose(nil)
            }, onOpenSettings: { [weak self] in
                self?.popover?.performClose(nil)
                self?.showSettingsWindow()
            })
        )
        self.popover = popover
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }

    @objc private func openHistoryPanel() {
        togglePanel()
    }

    @objc private func openSettingsFromMenu() {
        popover?.performClose(nil)
        showSettingsWindow()
    }

    @objc private func pasteLatestFromMenu() {
        controller.pasteLatestAfterMenuCloses()
    }

    @objc private func quitApplication() {
        NSApp.terminate(nil)
    }

    private func showSettingsWindow() {
        if let window = settingsWindow {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 920, height: 620),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.center()
        window.title = "iPaste 设置"
        window.delegate = self
        window.contentViewController = NSHostingController(
            rootView: MainSettingsView(controller: controller, settings: settings, onShortcutsChanged: { [weak self] in
                self?.configureShortcuts(fallbackToDefaults: false) ?? false
            })
        )
        settingsWindow = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func configureStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "doc.on.clipboard", accessibilityDescription: "iPaste")
        item.button?.target = self
        item.button?.action = #selector(handleStatusItemClick(_:))
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        statusItem = item
    }

    private func currentTargetApp() -> NSRunningApplication? {
        let app = NSWorkspace.shared.frontmostApplication
        guard app?.bundleIdentifier != Bundle.main.bundleIdentifier else { return lastTargetApp }
        return app
    }

    private func showStatusMenu() {
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "打开历史面板", action: #selector(openHistoryPanel), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "设置", action: #selector(openSettingsFromMenu), keyEquivalent: ","))
        menu.addItem(NSMenuItem(title: "复制并粘贴最近一条", action: #selector(pasteLatestFromMenu), keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "退出 iPaste", action: #selector(quitApplication), keyEquivalent: "q"))
        menu.items.forEach { $0.target = self }

        statusItem?.menu = menu
        statusItem?.button?.performClick(nil)
        statusItem?.menu = nil
    }

    @discardableResult
    private func configureShortcuts(fallbackToDefaults: Bool = true) -> Bool {
        shortcutManager.onShowPanel = { [weak self] in self?.togglePanel() }
        shortcutManager.onPasteLatest = { [weak self] in
            guard let self else { return }
            self.controller.pasteLatest()
        }
        if !shortcutManager.register(showPanel: settings.showPanelShortcut, pasteLatest: settings.pasteLatestShortcut) {
            if fallbackToDefaults {
                settings.restoreDefaultShortcuts()
                _ = shortcutManager.register(showPanel: settings.showPanelShortcut, pasteLatest: settings.pasteLatestShortcut)
            }
            return false
        }
        return true
    }
}
