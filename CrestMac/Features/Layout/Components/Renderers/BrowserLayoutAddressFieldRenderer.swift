import SwiftUI

/// The address field: the page's address, which pages with a Space swipe and
/// opens the command palette in place, and in the Library's side the
/// Library's search while it is open. Down a rail it is a button that opens
/// the field. The editor draws a picture of it, or down a rail what stands in
/// for it.
struct BrowserLayoutAddressFieldRenderer: BrowserLayoutComponentRenderer {
    // MARK: - Variables

    let slot: BrowserLayoutComponentSlot

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var model: BrowserRootModel { slot.context.model }
    private var context: BrowserLayoutPieceContext { slot.context }
    private var piece: LayoutPiece { slot.piece }
    private var kind: LayoutPieceKind { slot.piece.kind }
    private var form: BrowserLayoutPieceForm { slot.form }

    // MARK: - Actions - Presentation

    var body: some View {
        if context.isInEditor, !form.isRail {
            BrowserLayoutAddressPicture(context: context, piece: piece)
        } else if context.isInEditor {
            BrowserLayoutFieldStandIn(kind: kind, form: form)
        } else {
            addressField
        }
    }

    @ViewBuilder private var addressField: some View {
        if let space = model.browser.shownSpace {
            if form.isRail {
                BrowserLayoutGlyphButton(title: String(localized: kind.title), symbol: kind.symbol, slot: slot) {
                    model.chrome.openLocation(model.address)
                }
            } else if form.isInSide {
                // In the Library's side, the field turns into the Library's
                // search while it is open, as the sidebar's field does.
                ZStack {
                    if let surface = context.sidebar.utilityPresentation.surface, standsInPagerSide {
                        librarySearch(surface, in: space)
                            .transition(.opacity)
                    } else {
                        liveAddress(space)
                            .transition(.opacity)
                    }
                }
                .animation(
                    CrestMotion.spaceSwipe.unlessReducingMotion(reduceMotion),
                    value: context.sidebar.utilityPresentation.surface != nil)
            } else {
                liveAddress(space)
            }
        }
    }

    /// The field as it stands in the window, paging with a Space swipe, or
    /// at rest in the editor's picture.
    @ViewBuilder private func liveAddress(_ space: SpaceModel) -> some View {
        if context.isInEditor {
            addressBand(space)
        } else {
            pagedAddress(space)
        }
    }

    /// The field as a Space swipe pages it: the field stays, and each Space
    /// the swipe has in view draws its address and buttons in it, sliding
    /// through as the swipe goes, so the address the swipe leaves slides out
    /// and the arriving one slides in behind it.
    private func pagedAddress(_ space: SpaceModel) -> some View {
        let swipe = model.layoutSwipe
        let sample = swipe.sample
        let spaceIDs = swipe.spaceIDs(shownID: space.id)
        return GeometryReader { proxy in
            ZStack {
                ForEach(spaceIDs, id: \.self) { spaceID in
                    if let shown = model.browser.spaceModel(spaceID) {
                        addressBand(space, showing: shown)
                            .frame(width: proxy.size.width, height: proxy.size.height)
                            .modifier(BrowserLayoutSpacePage(sample: sample, spaceID: spaceID, step: proxy.size.width))
                            .allowsHitTesting(spaceID == space.id)
                            .accessibilityHidden(spaceID != space.id)
                    }
                }
            }
            // A settling slide moves the contents on its own curve, wherever
            // the field stands.
            .animation(swipe.settleAnimation, value: sample)
        }
        .environment(\.browserAddressFieldDrawsSurface, false)
        .modifier(BrowserLayoutSpacePageEnds(travel: swipe.travel, softens: sample != nil && !reduceMotion))
        .background { addressSurface(space) }
    }

    /// The field's surface under the contents a swipe pages, which stays as
    /// they slide: the shown page loading across it, its ring while the
    /// field is edited, and a click on it opening the field.
    private func addressSurface(_ space: SpaceModel) -> some View {
        let page = model.pages.activePage
        let handoff = model.commandPaletteHandoff(reduceMotion: reduceMotion)
        return Color.clear
            .browserAddressFieldSurface(
                metrics: BrowserInteractionCapabilities().addressFieldMetrics,
                progress: 0,
                progressProvider: { page?.estimatedProgress ?? 0 },
                isLoading: page?.live.isLoading == true,
                isEditing: model.isAddressEditingBinding.wrappedValue,
                branding: space.settings.look,
                activate: { model.chrome.openLocation(model.address) }
            )
            .modifier(SurfaceToneAppearance())
            // It goes as the field turns into the command palette, as the
            // field's own surface does.
            .animation(handoff.fieldAnimation.unlessReducingMotion(reduceMotion)) {
                $0.opacity(handoff.fieldOpacity)
            }
    }

    /// Whether the piece stands in the side that holds the Space pager,
    /// where the Library opens.
    private var standsInPagerSide: Bool {
        guard let primary = context.plan.primary, primary.mountsPager else { return false }
        return primary.region.items.contains { item in
            BrowserLayoutPlan.pieces(in: item).contains { $0.id == piece.id }
        }
    }

    /// The search of the Space's Library, led by the Space's crest and
    /// ending with the switch between rows and tiles.
    private func librarySearch(_ surface: BrowserUtilitySurface, in space: SpaceModel) -> some View {
        let sidebar = context.sidebar
        return BrowserUtilitySearchToolbar(
            surface: surface,
            searchText: sidebar.utilitySearchText,
            morphNamespace: context.commandSurfaceNamespace,
            morph: .utilitySearch(spaceID: space.id),
            space: space.identity,
            focusRequest: sidebar.utilityPresentation.searchFocusRequest,
            consumeFocusRequest: { request, surface in
                guard !sidebar.spaceAccess.isLocked(space) else { return false }
                return sidebar.utilityPresentation.consumeSearchFocusRequest(request, for: surface)
            }
        )
        // In the field's own ink, as the address field is.
        .modifier(SurfaceToneAppearance())
    }

    private func addressBand(_ space: SpaceModel, showing: SpaceModel? = nil) -> some View {
        SpaceSidebarAddressBand(
            space: space,
            offersSiteControls: !model.browser.isDeleting(space.id),
            selectedTabID: model.browser.selectedTabID(in: space.id),
            pages: model.pages,
            spaceAccess: model.spaceAccess,
            capabilities: BrowserInteractionCapabilities(),
            address: model.addressBinding,
            isAddressEditing: model.isAddressEditingBinding,
            addressSpaceID: { model.addressSpaceID },
            addressFocusRequest: model.chrome.addressFocusRequest,
            activateAddress: { model.chrome.openLocation(model.address) },
            submitAddress: model.submitAddress,
            commandSurfaceNamespace: context.commandSurfaceNamespace,
            commandPaletteHandoff: model.commandPaletteHandoff(reduceMotion: reduceMotion),
            siteControlPresentationChanged: {
                model.chrome.utilityPresentation.setSiteControlPresented($0)
            },
            siteControlContextMenuPresentationChanged: {
                model.chrome.utilityPresentation.setSiteControlContextMenuPresented($0)
            },
            // Down a side, its piece stands in line with the
            // Space's pages.
            horizontalInset: 0,
            // A Site Controls piece of its own takes the page's
            // prompts; the field keeps its other buttons.
            showsSiteControlButton: !context.plan.showsSiteControlsAlone,
            held: context.plan.heldButtons(of: piece),
            heldPieces: context,
            showing: showing
        )
        .modifier(SurfaceToneAppearance())
        .environment(\.guardsTitleBarInput, false)
    }

    // MARK: - Actions - Outside a Piece

    /// The width the field is drawn at in the editor's tray, and how far it
    /// is scaled, which keeps its words legible in the well.
    private static let pictureWidth: CGFloat = 168
    private static let pictureScale: CGFloat = 0.8

    /// The buttons the field holds, and what it shows and how it looks.
    static func settings(_ editing: BrowserLayoutPieceSettings) -> BrowserLayoutAddressFieldSettings {
        BrowserLayoutAddressFieldSettings(editing: editing)
    }

    /// Opens the palette where the field would.
    static func foldedItem(_ folded: BrowserLayoutFoldedPiece) -> some View {
        let model = folded.context.model
        return Button(String(localized: "Open Location"), systemImage: folded.kind.symbol) {
            model.chrome.openLocation(model.address)
        }
    }

    /// The field as it stands across a bar, scaled into the well.
    static func picture(_ picture: BrowserLayoutComponentPicture) -> some View {
        BrowserLayoutFieldStandIn(kind: picture.kind, form: .bar)
            .frame(width: pictureWidth, height: BrowserLayoutPlan.fieldHeight)
            .scaleEffect(pictureScale)
            .frame(width: pictureWidth * pictureScale, height: BrowserLayoutPlan.fieldHeight * pictureScale)
    }

    /// A long mark across a row.
    static func rowMark() -> some View {
        Capsule().fill(.tertiary)
            .frame(minWidth: 8, maxWidth: 34).frame(height: BrowserLayoutDiagramDot.stroke + 1)
    }
}
