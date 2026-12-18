import SwiftUI

/// The control a tab row carries while the Space's running share may capture
/// the tab instead: Meet's share-screen emblem, in ink on Crest's butter.
///
/// It appears when the row is revealed — the pointer rests on it, it is a tab a
/// window shows, or the selection's keyboard focus is on it — and never while a
/// drag is in flight. Pressing it asks the core for the switch and does nothing
/// else: it selects nothing, opens nothing and starts no drag.
struct BrowserSidebarTabShareControl: View {
    // MARK: - Variables

    let configuration: BrowserSidebarTabRowConfiguration
    @Binding var isHovering: Bool

    @Environment(BrowserSidebarInteractionState.self) private var sidebarInteraction
    @Environment(CrestCore.self) private var core: CrestCore?

    var body: some View {
        Button {
            guard configuration.isCurrentAndUnlocked else { return }
            configuration.context.shareThisTab(configuration.tab.id)
        } label: {
            BrowserTabShareEmblem()
                .frame(width: metrics.controlSize.width, height: metrics.controlSize.height)
                .contentShape(.rect)
        }
        .modifier(BrowserSidebarTabTrailingControlStyle(metrics: metrics))
        .opacity(isRevealed ? 1 : 0)
        .disabled(!configuration.isCurrentAndUnlocked || !configuration.isAvailableForDisplay)
        .allowsHitTesting(isRevealed)
        .accessibilityHidden(!isRevealed)
        .help(Text(BrowserTabShareEmblem.title))
        .accessibilityLabel(Text(BrowserTabShareEmblem.title))
        .accessibilityValue(Text(configuration.tab.shownTitle(in: configuration.isLoaded ? core?.state : nil)))
    }

    /// Whether the row is asking for its controls, with the same timing the
    /// trailing control uses.
    private var isRevealed: Bool {
        guard !isDragging else { return false }
        return metrics.isRevealed(
            isHovering: isHovering,
            isSelected: configuration.isSelected || isKeyboardFocused
        )
    }

    /// Whether the keyboard's focus, rather than the pointer, rests on the row.
    private var isKeyboardFocused: Bool {
        let selection = configuration.browser.tabMultiSelection
        return selection.isEngaged && selection.ownsKeyboardFocus
            && selection.focusedItem == BrowserSelectionItemID.tab(configuration.tab.id)
    }

    /// Whether a drag owns the row's presses, which a control inside it must
    /// not compete with.
    private var isDragging: Bool {
        sidebarInteraction.tabDragState.item != nil || sidebarInteraction.sidebarReorderState.hasLiftInFlight
    }

    private var metrics: BrowserTabTrailingControlMetrics {
        configuration.trailingControlMetrics
    }
}
