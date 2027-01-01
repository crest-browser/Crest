import SwiftUI

/// Setup lets people choose a blocking level before opening a window.
struct BrowserAdBlockingLevelSection: View {
    let core: CrestCore

    var body: some View {
        let lists = core.state.filterLists
        let level = Binding(get: { lists.level }, set: choose)
        let reset = CrestResettableSetting(title: "Blocking", isDefault: !lists.isCustomized) {
            choose(lists.level)
        }
        Section {
            CrestCustomizedChoiceRow(
                title: "Blocking", setting: reset, note: Text("Customized"),
                isCustomized: lists.isCustomized
            ) {
                Picker("Blocking", selection: level) {
                    ForEach(ContentBlockingLevel.all, id: \.self) { level in
                        Text(level.title).tag(level)
                    }
                }
                .accessibilityValue(
                    lists.isCustomized
                        ? Text("\(Text(lists.level.title)), customized") : Text(lists.level.title)
                )
                .accessibilityIdentifier("ad-blocking-level")
            }
        } header: {
            CrestSettingsSectionHeading(title: "Ad Blocking")
        } footer: {
            Text(lists.level.summary)
        }
    }

    private func choose(_ level: ContentBlockingLevel) {
        _ = try? core.send(SetContentBlockingLevel(level: level))
    }
}
