import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var session: DictationSession
    @EnvironmentObject var preferences: Preferences
    @EnvironmentObject var models: ModelController
    let permissions: PermissionActions
    let permissionStatus: PermissionsService
    let shortcuts: ShortcutController
    @State private var selectedTab = 0
    
    var body: some View {
        NavigationSplitView {
            List(selection: $selectedTab) {
                Label("Model", systemImage: "cpu")
                    .tag(0)
                Label("Vocabulary", systemImage: "text.book.closed")
                    .tag(1)
                Label("Shortcuts", systemImage: "keyboard")
                    .tag(2)
                Label("Permissions", systemImage: "lock.shield")
                    .tag(3)
                Label("About", systemImage: "info.circle")
                    .tag(4)
            }
            .listStyle(.sidebar)
            .frame(minWidth: 150)
        } detail: {
            Group {
                switch selectedTab {
                case 0:
                    ModelSettingsView()
                case 1:
                    VocabularySettingsView()
                case 2:
                    ShortcutSettingsView(shortcuts: shortcuts)
                case 3:
                    PermissionsSettingsView(permissions: permissions, permissionStatus: permissionStatus)
                case 4:
                    AboutView()
                default:
                    ModelSettingsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .navigationSplitViewStyle(.balanced)
        .frame(minWidth: 600, minHeight: 500)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .environmentObject(session)
        .environmentObject(preferences)
        .environmentObject(models)
    }
}
