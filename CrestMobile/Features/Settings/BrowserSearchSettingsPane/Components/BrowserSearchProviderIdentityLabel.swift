import SwiftUI

/// A search provider's icon and name, as a label. A picker's menu draws a
/// label as its icon's image and its text with nothing between, so on a
/// touch screen the image carries the room after the icon.
struct BrowserSearchProviderIdentityLabel: View {
    let provider: SearchProvider
    var profileID: UUID? = nil
    var title: String? = nil

    var body: some View {
        Label {
            Text(title ?? provider.title)
        } icon: {
            BrowserSearchProviderIcon(
                provider: provider,
                profileID: profileID,
                size: CrestSpacing.extraLarge,
                trailingRoom: CrestSpacing.small
            )
        }
        .labelStyle(.titleAndIcon)
        .padding(.vertical, CrestSpacing.extraSmall)
    }
}
