import SwiftUI

struct BrowserSettingsOptionLabel: MenuIconDrawing {
    // MARK: - Variables

    let title: String

    // MARK: - Actions - Drawing

    func folderMenuIcon(_ value: FolderMenuIcon) -> some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: value.symbol).foregroundStyle(value.tint.color)
        }
    }

    func spaceCrestMenuIcon(_ value: SpaceCrestMenuIcon) -> some View {
        BrowserSpaceIdentityLabel(
            identity: BrowserSpaceIdentity(crest: value, name: title),
            iconSize: CrestSpaceChipMetrics.menuIconSize)
    }

    func symbolMenuIcon(_ value: SymbolMenuIcon) -> some View {
        Label(title, systemImage: value.symbol)
    }

    func tintedSymbolMenuIcon(_ value: TintedSymbolMenuIcon) -> some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: value.symbol).foregroundStyle(value.tint.color)
        }
    }
}
