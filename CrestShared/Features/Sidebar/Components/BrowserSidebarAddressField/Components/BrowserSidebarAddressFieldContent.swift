import SwiftUI

/// The single row inside the address field: leading glyph or site control, the
/// address itself, the clear control, the trailing site control, and the
/// buttons the layout puts in the field.
struct BrowserSidebarAddressFieldContent<
    LeadingAccessory: View,
    TrailingAccessory: View,
    HeldButton: View
>: View {
    let configuration: BrowserSidebarAddressFieldConfiguration
    private let leadingAccessory: LeadingAccessory
    private let trailingAccessory: TrailingAccessory
    /// How each button the field holds draws.
    private let heldButton: (BrowserAddressHeldButtons.Button) -> HeldButton

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Whether the pointer is over the field, which brings out the buttons it
    /// holds on hover.
    @State private var isHovering = false

    init(
        configuration: BrowserSidebarAddressFieldConfiguration,
        @ViewBuilder leadingAccessory: () -> LeadingAccessory,
        @ViewBuilder trailingAccessory: () -> TrailingAccessory,
        @ViewBuilder heldButton: @escaping (BrowserAddressHeldButtons.Button) -> HeldButton
    ) {
        self.configuration = configuration
        self.leadingAccessory = leadingAccessory()
        self.trailingAccessory = trailingAccessory()
        self.heldButton = heldButton
    }

    var body: some View {
        // The field stays put as it shows another Space: the address and
        // the site's controls pop out and the new Space's pop in, unless
        // both Spaces show only the prompt.
        let held = configuration.heldButtons
        HStack(spacing: configuration.metrics.contentSpacing) {
            if !held.leadingKept.isEmpty {
                heldRow(held.leadingKept)
            }

            if configuration.showsLeadingAccessory || configuration.showsPlaceholderGlyph {
                BrowserAddressSwap(swapID: configuration.swapID) { leadingControl }
            }

            BrowserAddressContent(
                text: configuration.text,
                isEditing: configuration.isEditing,
                displayAddress: configuration.displayAddress,
                focusRequest: configuration.focusRequest,
                activate: configuration.activate,
                editorAccessibilityLabel: configuration
                    .addressAccessibilityLabel,
                editorAccessibilityIdentifier: configuration
                    .addressAccessibilityIdentifier,
                summaryAccessibilityIdentifier: configuration
                    .addressDisplayAccessibilityIdentifier,
                prompt: configuration.prompt,
                swapID: configuration.swapID,
                display: BrowserDeviceAppearanceStore.shared.address.display,
                submit: configuration.submit
            )
            .modifier(
                BrowserSidebarTrailingControlClearance(
                    width: BrowserAddressHeldButtons.width(
                        of: held.trailingFloating, spacing: configuration.metrics.accessorySpacing),
                    isActive: showsFloating,
                    leadingWidth: BrowserAddressHeldButtons.width(
                        of: held.leadingFloating, spacing: configuration.metrics.accessorySpacing))
            )
            .overlay(alignment: .leading) {
                if showsFloating, !held.leadingFloating.isEmpty {
                    heldRow(held.leadingFloating)
                        .transition(.opacity)
                }
            }
            .overlay(alignment: .trailing) {
                if showsFloating, !held.trailingFloating.isEmpty {
                    heldRow(held.trailingFloating)
                        .transition(.opacity)
                }
            }

            if configuration.showsClearControl {
                BrowserSidebarAddressClearButton(
                    text: configuration.text,
                    font: configuration.metrics.clearControlFont
                )
            }

            if configuration.showsTrailingAccessory {
                // A row of its own: the swap stacks what it holds in one
                // place, which would draw two controls over each other.
                BrowserAddressSwap(swapID: configuration.swapID) {
                    HStack(spacing: configuration.metrics.accessorySpacing) { trailingAccessory }
                }
            }

            if !held.trailingKept.isEmpty {
                heldRow(held.trailingKept)
            }
        }
        .onHover { hovering in
            guard held.floats else { return }
            withAnimation(CrestMotion.controlState.unlessReducingMotion(reduceMotion)) { isHovering = hovering }
        }
        // The site's controls can follow the Space a moment later, once its
        // page is ready. They pop with the address's timing, and it moves
        // aside for them as smoothly.
        .animation(siteControlsAnimation, value: configuration.hasActiveSite)
        .animation(CrestMotion.addressSwap.unlessReducingMotion(reduceMotion), value: configuration.swapID)
    }

    /// The site's controls popping in as the address does, or out as the
    /// old address does.
    private var siteControlsAnimation: Animation? {
        let animation = configuration.hasActiveSite ? CrestMotion.addressSwapIn : CrestMotion.addressSwapOut
        return animation.unlessReducingMotion(reduceMotion)
    }

    /// Whether the buttons held on hover show: while the pointer is over
    /// the field and it isn't being edited.
    private var showsFloating: Bool {
        isHovering && !configuration.isEditing.wrappedValue && configuration.heldButtons.floats
    }

    private func heldRow(_ buttons: [BrowserAddressHeldButtons.Button]) -> some View {
        HStack(spacing: configuration.metrics.accessorySpacing) {
            ForEach(buttons) { heldButton($0) }
        }
    }

    @ViewBuilder
    private var leadingControl: some View {
        if configuration.showsLeadingAccessory {
            leadingAccessory
        } else if configuration.showsPlaceholderGlyph {
            BrowserSidebarAddressPlaceholderGlyph(
                isSecure: configuration.isSecure,
                metrics: configuration.metrics
            )
        }
    }
}
