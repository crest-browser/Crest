import SwiftUI

extension SettingsSurface: Identifiable {
    var id: Self { self }
}

extension View {
    func browserSettingsSheet<Item: Identifiable, Content: View>(
        _ item: Binding<Item?>, @ViewBuilder section: @escaping (Item) -> Content
    ) -> some View where Item.ID == SettingsSurface {
        sheet(item: item) { presented in
            VStack {
                Form { section(presented) }
                    .formStyle(.grouped)
                Button("Done") { item.wrappedValue = nil }
                    .keyboardShortcut(.defaultAction)
                    .padding(.bottom, CrestSpacing.large)
            }
            .frame(
                width: presented.id == .appIcon
                    ? BrowserSettingsLayout.minimumPageWidth : BrowserSettingsLayout.formColumnWidth, height: 500)
        }
    }
}
