import SwiftUI

/// The widgets, which show only while they have something to show: down a
/// wide side as the sidebar's widget deck, and anywhere else as the front
/// widget's own form, which opens its card. The editor draws the deck, or its
/// front widget, with what it shows now or a sample.
struct BrowserLayoutWidgetsRenderer: BrowserLayoutComponentRenderer {
    // MARK: - Static Variables

    static let traySection: BrowserLayoutTraySection? = .extras

    // MARK: - Variables

    let slot: BrowserLayoutComponentSlot

    @Environment(\.browserSidebarWidgetRuntime) private var widgetRuntime

    private var model: BrowserRootModel { slot.context.model }
    private var context: BrowserLayoutPieceContext { slot.context }
    private var piece: LayoutPiece { slot.piece }
    private var kind: LayoutPieceKind { slot.piece.kind }
    private var form: BrowserLayoutPieceForm { slot.form }

    private var metrics: BrowserSidebarNavigationControlMetrics {
        BrowserInteractionCapabilities().navigationControlMetrics
    }

    // MARK: - Actions - Presentation

    var body: some View {
        let tabs = BrowserSidebarWidgetTabs(context: context.sidebar, pages: model.pages)
        if form == .column, context.isInEditor {
            BrowserLayoutEditorWidgets(tabs: tabs)
        } else if form == .column {
            if BrowserSidebarWidgetHost.isShown(
                sidebarIsPresented: true, isPrivateBrowsing: model.browser.isPrivateBrowsing)
            {
                BrowserSidebarWidgetHost(
                    capabilities: BrowserSidebarWidgetTabs.capabilities,
                    activateMediaSession: tabs.activate,
                    ownerFaviconData: tabs.faviconData,
                    offersLooks: true
                )
                .modifier(BrowserSidebarWidgetDeckWheel())
            }
        } else {
            BrowserLayoutWidgetPiece(
                kind: kind, form: form,
                instance: widgetInstance ?? (context.isInEditor ? BrowserLayoutEditorWidgets.sample : nil), tabs: tabs,
                controlSize: metrics.controlSize, cardEdge: railCardEdge, spansRows: slot.spansRows)
        }
    }

    /// Where a rail's widget opens its card: out over the page, as a rail's
    /// folder does. A bar leaves it to the window.
    private var railCardEdge: Edge? {
        guard form.isRail else { return nil }
        let isTrailing =
            context.plan.side(along: .trailing)?.region.items
            .contains { BrowserLayoutPlan.pieces(in: $0).contains { $0.id == piece.id } } == true
        return isTrailing ? .leading : .trailing
    }

    /// The widget in front of the deck, which the piece shows across a bar
    /// or down a rail, and which a private window never shows.
    private var widgetInstance: BrowserSidebarWidgetInstance? {
        context.frontWidget(of: kind, in: widgetRuntime)
    }

    // MARK: - Actions - Outside a Piece

    /// Down a wide side, whether the widgets show compact or as cards.
    @ViewBuilder static func settings(_ editing: BrowserLayoutPieceSettings) -> some View {
        if editing.form == .column {
            let appearance = editing.appearance
            BrowserLayoutSettingsSection(title: "Look") {
                Picker(
                    "Look",
                    selection: Binding(
                        get: { appearance.widgetLook },
                        set: { look in withAnimation(CrestMotion.spaceSwipe) { appearance.widgetLook = look } })
                ) {
                    ForEach(WidgetLook.all, id: \.self) { choice in
                        Text(choice.title).tag(choice)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
        }
    }
}
