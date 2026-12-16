import SwiftUI

/// The Settings window content: the sidebar of panes and the selected pane, titled with its name.
struct SettingsLayout<Detail: View>: View {
    @Binding var selection: SettingsPane
    let detail: Detail

    var body: some View {
        NavigationSplitView(columnVisibility: .constant(.all)) {
            SettingsSidebar(selection: $selection)
                .navigationSplitViewColumnWidth(SettingsMetrics.sidebarWidth)
                .toolbar(removing: .sidebarToggle)
        } detail: {
            detail
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .navigationTitle(selection.title)
        }
        .navigationSplitViewStyle(.balanced)
        .tint(Color.svAccent)
        .frame(minWidth: SettingsMetrics.minWidth, minHeight: SettingsMetrics.minHeight)
    }
}
