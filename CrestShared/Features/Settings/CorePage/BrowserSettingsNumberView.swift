import SwiftUI

struct BrowserSettingsNumberView: View {
    // MARK: - Variables

    let row: SettingsRow
    let number: SettingsNumberControl
    let presenter: BrowserSettingsPagePresenter

    // MARK: - Actions - Drawing

    var body: some View {
        let binding = Binding(get: { number.value }, set: change)
        let title = LocalizedStringKey(row.title)
        CrestSettingSlider(
            title, value: CrestSettingValue(binding, default: number.value),
            range: number.minimum...number.maximum,
            step: number.step,
            readout: CrestSettingSliderReadout(label: readout),
            identifier: row.item.accessibilityIdentifier
        )
    }

    private func change(_ value: Double) {
        switch number.target {
        case .settingsAppearanceNumberTarget(let target):
            presenter.send(SetAppearanceNumber(number: target.number, value: value))
        case .settingsSurfaceMaterialTarget:
            let index = Int(value.rounded())
            guard SurfaceMaterial.all.indices.contains(index) else { return }
            presenter.send(ChooseSurfaceMaterial(material: SurfaceMaterial.all[index]))
        }
    }

    private nonisolated func readout(_ value: Double) -> String {
        guard number.readoutInterval > 0 else { return number.readout }
        let index = Int(((value - number.minimum) / number.readoutInterval).rounded())
        return number.readouts.indices.contains(index) ? number.readouts[index] : number.readout
    }
}
