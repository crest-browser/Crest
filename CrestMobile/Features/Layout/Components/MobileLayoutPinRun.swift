import SwiftUI

/// The shown Space's pinned tabs as icons, side by side across a bar or down a
/// rail. They scroll where they have less room than they need.
struct MobileLayoutPinRun: View {
    // MARK: - Variables

    let isDown: Bool
    let name: MobileLayoutPieceSummary
    let context: MobileLayoutPieceContext

    var body: some View {
        if let space = context.shownSpace, !context.spaceAccess.isLocked(space), let list = context.list(of: space) {
            let pins = space.shownPins
            let length = CGFloat(pins.count) * MobileLayoutTabChip.pinWidth
            let line = isDown ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
            ScrollView(isDown ? .vertical : .horizontal) {
                line {
                    ForEach(pins) { pin in
                        MobileLayoutTabChip(
                            row: SidebarRow(
                                id: pin.id, kind: .tab, parentFolderID: nil, depth: 0, members: [pin.id]),
                            list: list, look: .pin, context: context)
                    }
                }
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize, axes: isDown ? .vertical : .horizontal)
            .frame(maxWidth: isDown ? .infinity : length, maxHeight: isDown ? length : nil)
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Pinned Tabs")
            // The editor keeps a place for them while a Space has none.
            .overlay { if pins.isEmpty, context.isArranging { Image(systemName: name.symbol) } }
            .frame(minWidth: pins.isEmpty && context.isArranging ? MobileLayoutTabChip.pinWidth : nil)
            .frame(minHeight: pins.isEmpty && context.isArranging ? MobileLayoutTabChip.height : nil)
        }
    }
}
