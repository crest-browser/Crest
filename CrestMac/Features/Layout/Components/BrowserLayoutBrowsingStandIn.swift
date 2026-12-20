import SwiftUI

/// What stands for the shown Space's tabs where nothing of them may show: a
/// lock while the Space is locked, and in the layout editor, plain chips in
/// the piece's form, so no title, icon or folder of the person's reaches the
/// editor, its lifted copies or VoiceOver.
struct BrowserLayoutBrowsingStandIn: View {
    // MARK: - Static Variables

    /// How many chips the editor draws for a piece of tabs.
    private static let chipCount = 3

    // MARK: - Variables

    let kind: LayoutPieceKind
    let form: BrowserLayoutPieceForm
    /// Whether the Space is locked, which shows a lock in place of the chips.
    let isLocked: Bool

    // MARK: - Actions - Presentation

    var body: some View {
        Group {
            if isLocked {
                Image(systemName: "lock.fill")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: form.isAcross ? .infinity : 60)
            } else if form.isAcross {
                HStack(spacing: BrowserLayoutPlan.gutter) {
                    ForEach(0..<Self.chipCount, id: \.self) { _ in chip }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                VStack(spacing: BrowserLayoutPlan.gutter) {
                    ForEach(0..<Self.chipCount, id: \.self) { _ in chip }
                }
                .frame(maxWidth: .infinity, alignment: .top)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isLocked ? Text("Locked") : Text(kind.title))
    }

    /// A tab's chip, rounded as the strip's are, or a pin's tile.
    private var chip: some View {
        RoundedRectangle(
            cornerRadius: kind.role.standsAsPins ? CrestRadius.compact : BrowserLayoutPlan.chipRadius,
            style: .continuous
        )
        .fill(Color.primary.opacity(0.08))
        .frame(
            width: form.isRail ? 28 : (form.isAcross ? (kind.role.standsAsPins ? 28 : 110) : nil),
            height: form.isAcross || form.isRail ? 28 : 26
        )
        .frame(maxWidth: form.isAcross || form.isRail ? nil : .infinity)
    }
}
