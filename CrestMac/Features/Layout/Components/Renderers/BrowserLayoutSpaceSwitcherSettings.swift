import SwiftUI

/// The Space switcher's own settings in the editor's column.
struct BrowserLayoutSpaceSwitcherSettings: View {
    // MARK: - Variables

    let appearance: BrowserDeviceAppearanceStore

    // MARK: - Actions - Presentation

    /// How the Space switcher shows its Spaces, and whether it fits them to
    /// its well or keeps the size the person sets, which then scrolls.
    var body: some View {
        let display = Binding(
            get: { appearance.spaceIcons },
            set: { display in withAnimation(CrestMotion.styleChange) { appearance.chosenSpaceIcons = display } })
        BrowserLayoutSettingsSection(title: "Look") {
            Picker("Look", selection: display) {
                ForEach(BrowserSpaceIconDisplay.all) { choice in
                    Text(choice.title).tag(choice)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
        if !appearance.spaceIcons.showsDots {
            let sizing = Binding(
                get: { appearance.spaceIconSizing },
                set: { sizing in withAnimation(CrestMotion.styleChange) { appearance.spaceIconSizing = sizing } })
            let fixed = !appearance.spaceIconSizing.fitsStrip
            BrowserLayoutSettingsSection(
                title: "Spaces",
                readout: fixed ? appearance.spaceIconScale.formatted(.percent.precision(.fractionLength(0))) : nil
            ) {
                Picker("Spaces", selection: sizing) {
                    ForEach(BrowserSpaceIconSizing.all, id: \.self) { choice in
                        Text(choice.title).tag(choice)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                if fixed {
                    Slider(
                        value: Binding(get: { appearance.spaceIconScale }, set: { appearance.spaceIconScale = $0 }),
                        in: BrowserSpaceIconSizing.scaleRange, step: BrowserSpaceIconSizing.scaleStep
                    ) {
                        Text("Space Size")
                    }
                    .labelsHidden()
                }
            }
        }
    }
}
