import SwiftUI

struct BrowserSettingsOptionLabel: MenuIconVisitor {
    // MARK: - Variables

    let title: String

    // MARK: - Actions - Drawing

    func spaceCrestMenuIcon(_ value: SpaceCrestMenuIcon) -> AnyView {
        AnyView(
            BrowserSpaceIdentityLabel(
                identity: BrowserSpaceIdentity(crest: value, name: title),
                iconSize: CrestSpaceChipMetrics.menuIconSize
            )
        )
    }

    func symbolMenuIcon(_ value: SymbolMenuIcon) -> AnyView {
        AnyView(Label(title, systemImage: value.symbol))
    }

    func tintedSymbolMenuIcon(_ value: TintedSymbolMenuIcon) -> AnyView {
        AnyView(
            Label {
                Text(title)
            } icon: {
                Image(systemName: value.symbol).foregroundStyle(value.tint.color)
            }
        )
    }
}
