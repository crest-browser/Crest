import SwiftUI

/// On a pointer row the control covers the title on hover. A touch row
/// always keeps a separate place for the control, except a part of a split's
/// one row, which has it only on the shown tab and offers it to VoiceOver on
/// the rest. While the sidebar picks, the row's circle stands there instead,
/// one for a whole split.
struct BrowserSidebarTabTrailingControl: ViewModifier {
    // MARK: - Variables

    let configuration: BrowserSidebarTabRowConfiguration
    @Binding var isHovering: Bool
    let isRenaming: Bool

    @Environment(BrowserSidebarInteractionState.self) private var sidebarInteraction
    @Environment(\.accessibilityVoiceOverEnabled) private var isVoiceOverEnabled
    @Environment(\.accessibilitySwitchControlEnabled) private var isSwitchControlEnabled

    // MARK: - Actions - Drawing

    func body(content: Content) -> some View {
        let metrics = configuration.trailingControlMetrics
        let reveal = isRevealed
        let action = reveal ? configuration.trailingAction : nil
        let held = reveal && !configuration.isLoaded && sidebarInteraction.holdsDelete(of: configuration.tab.id)
        let visible = action != nil && !held
        let isPicking = configuration.context.isPicking
        if metrics.isAlwaysVisible {
            HStack(spacing: configuration.metrics.contentSpacing) {
                content
                    .accessibilityActions {
                        if let action, visible, !isPicking, !configuration.showsTrailingControl,
                            configuration.isAvailableForDisplay
                        {
                            Button(String(localized: action.tooltip.text)) { perform(action) }
                        }
                    }
                if isPicking {
                    if !configuration.isSplitGroupMember {
                        BrowserTabPickButton(item: .tab(configuration.tab.id), context: configuration.context)
                    }
                } else if configuration.showsTrailingControl {
                    if let action, visible {
                        control(action)
                    } else {
                        Color.clear.frame(width: metrics.controlSize.width, height: metrics.controlSize.height)
                    }
                }
            }
        } else {
            content
                .modifier(BrowserSidebarTrailingControlClearance(width: metrics.controlSize.width, isActive: visible))
                .overlay(alignment: .trailing) {
                    if let action, visible {
                        control(action)
                    } else if held {
                        // A second click on Unload must not reopen the tab underneath.
                        Color.clear
                            .frame(width: metrics.controlSize.width, height: metrics.controlSize.height)
                            .contentShape(.rect)
                            .onTapGesture {}
                            .accessibilityHidden(true)
                    }
                }
        }
    }

    private func control(_ action: SidebarTabAction) -> some View {
        BrowserSidebarTabButton(configuration: configuration, action: action) { perform(action) }
    }

    /// Assistive technologies can reach the action without a pointer. On
    /// pointer rows the rename field keeps its whole width while editing.
    private var isRevealed: Bool {
        let metrics = configuration.trailingControlMetrics
        if isRenaming { return metrics.isAlwaysVisible }
        return metrics.isRevealed(isHovering: isHovering) || isVoiceOverEnabled || isSwitchControlEnabled
    }

    private func perform(_ action: SidebarTabAction) {
        if action == .unload {
            sidebarInteraction.holdDelete(
                of: configuration.tab.id, for: .milliseconds(SidebarTabAction.deleteHoldMilliseconds))
        }
        configuration.perform(action)
    }
}

private struct BrowserSidebarTabButton: View {
    @Environment(CrestCore.self) private var core: CrestCore?
    @Environment(\.closeTabKeysCloseShownTab) private var keysCloseShownTab
    let configuration: BrowserSidebarTabRowConfiguration
    let action: SidebarTabAction
    let perform: () -> Void

    var body: some View {
        let metrics = configuration.trailingControlMetrics
        let title = configuration.tab.shownTitle(in: configuration.isLoaded ? core?.state : nil)
        Button(action: perform) {
            BrowserSidebarTabTrailingControlLabel(systemName: action.symbol, metrics: metrics)
        }
        .modifier(BrowserSidebarTabTrailingControlStyle(metrics: metrics))
        .contentShape(.rect)
        .foregroundColor(action == .close ? .primary : nil)
        .opacity(action == .unload ? 1 : metrics.closeOpacity(isSelected: configuration.isSelected))
        .disabled(!configuration.isAvailableForDisplay)
        .commandHelp(
            configuration.isSelected && keysCloseShownTab ? action.command : nil,
            titled: String(localized: action.tooltip.text)
        )
        .accessibilityLabel(String(format: String(localized: action.accessibleLabel.text), title))
        #if os(macOS)
            .modifier(
                BrowserPlatformTabSelectionControl(
                    assignment: configuration.assignment,
                    isEnabled: action == .close && configuration.isAvailableForDisplay
                        && configuration.capabilities.allowsMultiSelection)
            )
        #endif
    }
}

/// A trailing control's glyph in its hit target, for a tab row or a folder header.
struct BrowserSidebarTabTrailingControlLabel: View {
    let systemName: String
    let metrics: BrowserTabTrailingControlMetrics

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: metrics.glyphSize, weight: metrics.glyphWeight))
            .frame(
                width: metrics.controlSize.width,
                height: metrics.controlSize.height
            )
            .contentShape(.rect)
    }
}

/// The chrome's hover-and-press treatment where a pointer can earn it, and a
/// plain button where nothing can.
struct BrowserSidebarTabTrailingControlStyle: ViewModifier {
    let metrics: BrowserTabTrailingControlMetrics

    @ViewBuilder
    func body(content: Content) -> some View {
        if metrics.usesChromeControlStyle {
            content.buttonStyle(
                CrestChromeButtonStyle(controlSize: metrics.controlSize)
            )
        } else {
            content.buttonStyle(.plain)
        }
    }
}
