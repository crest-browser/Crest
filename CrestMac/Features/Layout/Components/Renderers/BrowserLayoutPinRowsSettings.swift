import SwiftUI

/// How the pinned tabs fill their rows down a wide side, in the editor's
/// column.
struct BrowserLayoutPinRowsSettings: View {
    // MARK: - Variables

    let editing: BrowserLayoutPieceSettings

    private var appearance: BrowserDeviceAppearanceStore { editing.appearance }

    private var pinLayout: Binding<PinLayout> {
        Binding(
            get: { PinLayout.all.first { $0.preferredColumns == appearance.pinColumns } ?? .balanced },
            set: { appearance.pinColumns = $0.preferredColumns })
    }

    // MARK: - Actions - Presentation

    /// How the pinned tabs fill their rows: how many a row holds, and
    /// whether a short last row stretches across. Fewer to a row, the
    /// piece takes the rows its pins need.
    var body: some View {
        let pinLayout = Binding(
            get: { self.pinLayout.wrappedValue },
            set: { layout in
                self.pinLayout.wrappedValue = layout
                editing.holdPins()
            })
        BrowserLayoutSettingsSection(title: "Pins per Row", readout: String(localized: pinLayout.wrappedValue.title)) {
            Picker("Pins per Row", selection: pinLayout) {
                ForEach(PinLayout.all, id: \.self) { layout in
                    if layout.preferredColumns == 0 {
                        Text("Auto", comment: "Pins per row: as many as balances the rows.").tag(layout)
                    } else {
                        Text(layout.preferredColumns, format: .number).tag(layout)
                    }
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            // Seven choices fit the column at the small size.
            .controlSize(.small)
        }
        BrowserLayoutSettingsOption(title: 
            "Fill the Row", note: "A short last row stretches across the piece.",
            isOn: Binding(get: { appearance.pinsFillRow }, set: { appearance.pinsFillRow = $0 }))
    }
}
