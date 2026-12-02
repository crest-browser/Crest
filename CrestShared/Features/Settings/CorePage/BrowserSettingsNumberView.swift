import SwiftUI

struct BrowserSettingsNumberView: View {
    // MARK: - Variables

    let row: SettingsRow
    let number: SettingsNumberControl
    let presenter: BrowserSettingsPagePresenter

    // MARK: - Actions - Drawing

    var body: some View {
        let setting = CrestSettingValue(
            Binding(get: { number.value }, set: change), default: number.value)
        let title = LocalizedStringKey(row.title)
        CrestSettingSlider(
            title, value: setting,
            range: number.minimum...number.maximum,
            step: number.step,
            readout: CrestSettingSliderReadout(label: readout),
            identifier: row.item.accessibilityIdentifier,
            resetting: CrestResettableSetting(title: title, isDefault: row.reset == nil) {
                if let reset = row.reset { presenter.commit(reset) }
            },
            onEditingChanged: { _ in updateSidebarPreview() }
        )
        .onChange(of: number.value) { updateSidebarPreview() }
    }

    private func updateSidebarPreview() {
        #if os(macOS)
            if row.item == .sidebarRevealWidth { SidebarRevealWidthPreview.shared.adjusted() }
        #endif
    }

    private func change(_ value: Double) {
        presenter.send(SetSettingsNumber(target: number.target, value: value))
    }

    private nonisolated func readout(_ value: Double) -> String {
        guard number.readoutInterval > 0 else { return number.readout }
        let index = Int(((value - number.minimum) / number.readoutInterval).rounded())
        return number.readouts.indices.contains(index) ? number.readouts[index] : number.readout
    }
}
