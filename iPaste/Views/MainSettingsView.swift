import SwiftUI

struct MainSettingsView: View {
    @ObservedObject var controller: ClipboardController
    @ObservedObject var settings: AppSettingsStore
    let onShortcutsChanged: () -> Bool
    @State private var selectedSection: SettingsSection = .general

    var body: some View {
        NavigationSplitView {
            List(SettingsSection.allCases) { section in
                Button {
                    selectedSection = section
                } label: {
                    Label(section.title, systemImage: section.icon)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
                .foregroundStyle(selectedSection == section ? .primary : .secondary)
            }
            .frame(minWidth: 180)
        } detail: {
            switch selectedSection {
            case .general:
                GeneralSettingsView(settings: settings, onShortcutsChanged: onShortcutsChanged)
            case .filters:
                FilterSettingsView(settings: settings)
            case .data:
                DataManagementView(controller: controller, settings: settings)
            case .backup:
                BackupView(controller: controller, settings: settings)
            case .about:
                AboutView()
            }
        }
        .frame(minWidth: 920, minHeight: 620)
    }
}

private enum SettingsSection: String, CaseIterable, Identifiable {
    case general
    case filters
    case data
    case backup
    case about

    var id: String { rawValue }
    var title: String {
        switch self {
        case .general: return "常规设置"
        case .filters: return "过滤规则"
        case .data: return "数据管理"
        case .backup: return "备份"
        case .about: return "关于"
        }
    }
    var icon: String {
        switch self {
        case .general: return "switch.2"
        case .filters: return "line.3.horizontal.decrease.circle"
        case .data: return "tray.full"
        case .backup: return "externaldrive"
        case .about: return "info.circle"
        }
    }
}
