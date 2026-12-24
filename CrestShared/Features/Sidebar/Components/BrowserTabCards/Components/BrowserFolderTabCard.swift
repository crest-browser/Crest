import SwiftUI

/// A tab group as one card, the size of any other, as a folder is on a Home
/// Screen: its icon and name in the head, and under it a plate in the group's
/// color with small pictures of its first tabs and how many it holds. The
/// ring stands around it while the shown tab is inside. While the sidebar
/// picks, a tap picks the group, and its icon opens it.
///
/// What the card answers beyond the tap, its drag, its menu and what that
/// raises, belongs to the group, as it does for a group's header. While the
/// group stands open the card is out of sight, and what only one of the two
/// can have is the open group's.
struct BrowserFolderTabCard: View {
    // MARK: - Static Variables

    /// How far the group has opened as its card is gone.
    private static let goneAt: CGFloat = 0.25

    // MARK: - Variables

    let configuration: BrowserFolderGroupConfiguration
    let interaction: BrowserFolderGroupInteractionContext
    let card: BrowserTabCard
    /// Whether this is only a picture of the card, as above its menu, which
    /// answers nothing.
    var isPicture = false

    @Environment(BrowserSidebarInteractionState.self) private var sidebarInteraction: BrowserSidebarInteractionState?
    @Environment(\.openFolder) private var openFolder
    @Environment(\.openGroup) private var openGroup
    @State private var place = BrowserFolderCardPlace()
    @AccessibilityFocusState private var hasSpokenFocus: Bool

    private var folder: FolderStateModel { configuration.folder }
    private var context: BrowserSidebarListContext { configuration.context }

    /// The group while it stands open over the card, or nil.
    private var ownOpenGroup: BrowserOpenGroup? {
        guard !isPicture, let openGroup, openGroup.groupID == folder.id else { return nil }
        return openGroup
    }

    private var isRenaming: Bool {
        !isPicture && ownOpenGroup == nil
            && interaction.editingFolderRequest.wrappedValue == configuration.folderRuntimeAssignment
    }

    // MARK: - Actions - Presentation

    var body: some View {
        let shownTab = configuration.shownFolderTabID.flatMap { context.space.tabs.model($0) }
        let isPicking = !isPicture && context.isPicking
        let open: (() -> Void)? = isPicture ? nil : isPicking ? { pickGroup() } : { openCard() }
        let ownOpenGroup = ownOpenGroup
        BrowserTabCardFace(
            card: card, accent: BrowserTabCard.accent(of: context.space, shownAs: configuration.spacePresentation),
            isShown: !isPicture && shownTab != nil,
            isHighlighted: !isPicture && !isPicking
                && BrowserSidebarSelection.showsSelected(.folder(folder.id), in: context),
            isPicked: !isPicture && context.picks(.folder(folder.id)), open: open
        ) {
            BrowserTabCardHead(
                title: folder.shownTitle, titleSizeStep: card.titleSizeStep,
                spokenValue: Text("\(configuration.folderTabIDs.count) tabs"),
                isShown: isPicking ? context.picks(.folder(folder.id)) : shownTab != nil, isRenaming: isRenaming,
                open: open,
                openIcon: isPicking ? { openCard() } : nil,
                pickButton: isPicking ? BrowserTabPickButton(item: .folder(folder.id), context: context) : nil
            ) {
                BrowserFolderIcon(folder: folder, isExpanded: false, metrics: configuration.headerMetrics)
            } field: {
                nameField
            }
        } picture: {
            BrowserFolderCardPlate(folder: folder, tabs: tabs, context: context, card: card)
        }
        .modifier(BrowserTabCardPromotion(shownTab: zoomSource(for: shownTab), context: context))
        .overlay {
            if !isPicture, let state = sidebarInteraction?.sidebarReorderState {
                BrowserFolderCardDropHighlight(
                    state: state, folderID: folder.id, cornerRadius: card.cornerRadius)
            }
        }
        .modifier(BrowserOpenGroupFade(progress: ownOpenGroup?.isOpen == true ? 1 : 0, hidden: Self.goneAt, shown: 0))
        .accessibilityFocused($hasSpokenFocus)
        .onChange(of: ownOpenGroup) { previous, current in
            if current == nil, previous?.returnsToCard == true { hasSpokenFocus = true }
        }
        .onGeometryChange(for: CGRect.self) { proxy in
            proxy.frame(in: .global)
        } action: { [place] frame in
            place.measuredFrame = frame
        }
        .onAppear { place.isDrawn = true }
        .onDisappear { place.isDrawn = false }
    }

    /// The tab whose page zooms from the card: the shown one, unless a group
    /// that stands open has a card of its own for it.
    private func zoomSource(for shownTab: TabStateModel?) -> TabStateModel? {
        guard !isPicture, let shownTab else { return nil }
        guard let openGroup else { return shownTab }
        return context.space.tabIDs(inFolder: openGroup.groupID).contains(shownTab.id) ? nil : shownTab
    }

    /// The group's tabs, however deep, in the order the list has them.
    private var tabs: [TabStateModel] {
        configuration.folderTabIDs.compactMap { context.space.tabs.model($0) }
    }

    private var nameField: some View {
        BrowserSidebarNameField(
            prompt: folder.kind.namePrompt, draft: interaction.draftTitle, commit: interaction.commitTitle,
            cancel: interaction.cancelTitleEditing)
    }

    // MARK: - Actions - Opening

    /// Opens the group over the list, out of its card, unless the press ended
    /// a drag.
    private func openCard() {
        guard configuration.isCurrentAndUnlocked,
            sidebarInteraction?.sidebarReorderState.suppressesActivation != true
        else { return }
        openFolder?(BrowserFolderCardOrigin(folder: folder, context: context, card: card, place: place))
    }

    /// Picks the group with all it holds, or lets go of it, unless the press
    /// ended a drag.
    private func pickGroup() {
        guard sidebarInteraction?.sidebarReorderState.suppressesActivation != true else { return }
        BrowserSidebarPicks.press(.folder(folder.id), in: context)
    }
}

/// The plate under a group's head, in the group's color: up to four of its
/// tabs' pictures, two by two, and how many tabs it holds. Where only a strip
/// of the card shows, the pictures stand in one line that fits it.
private struct BrowserFolderCardPlate: View {
    // MARK: - Static Variables

    private static let iconSize: CGFloat = 18

    // MARK: - Variables

    let folder: FolderStateModel
    let tabs: [TabStateModel]
    let context: BrowserSidebarListContext
    let card: BrowserTabCard

    private var layout: BrowserFolderCardPlateLayout { BrowserFolderCardPlateLayout(card: card) }

    // MARK: - Actions - Presentation

    var body: some View {
        let layout = layout
        folder.displayColor.color
            .opacity(CrestOpacity.statusSurface)
            .overlay(alignment: .topLeading) {
                pictures(layout)
                    .padding(BrowserFolderCardPlateLayout.inset)
                    .frame(width: layout.shownSize.width, height: layout.shownSize.height, alignment: .topLeading)
                    .overlay(alignment: card.isCovered ? .trailing : .bottomTrailing) { count }
            }
    }

    private func pictures(_ layout: BrowserFolderCardPlateLayout) -> some View {
        let size = layout.pictureSize
        let inset = BrowserFolderCardPlateLayout.inset
        return LazyVGrid(
            columns: Array(repeating: GridItem(.fixed(size.width), spacing: inset), count: layout.columnCount),
            alignment: .leading, spacing: inset
        ) {
            ForEach(tabs.prefix(layout.pictureCount), id: \.id) { tab in
                BrowserTabCardPicture(tab: tab, context: context, size: size, iconSize: Self.iconSize)
                    .clipShape(.rect(cornerRadius: BrowserFolderCardPlateLayout.cornerRadius, style: .continuous))
            }
        }
        .fixedSize()
    }

    private var count: some View {
        Text(tabs.count, format: .number)
            .font(.caption.weight(.semibold).monospacedDigit())
            .foregroundStyle(.primary)
            .padding(.horizontal, CrestSpacing.small)
            .padding(.vertical, CrestSpacing.extraExtraSmall)
            .background(BrowserCardGround(shape: Capsule()))
            .padding(BrowserFolderCardPlateLayout.inset + CrestSpacing.extraSmall)
    }
}

/// A shape in the color cards stand on.
private struct BrowserCardGround<GroundShape: Shape>: View {
    let shape: GroundShape

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        shape.fill(BrowserTabCard.ground(in: colorScheme))
    }
}

/// Lights a group's card while letting go would put the lifted tabs in it. It
/// reads the drag itself, so only it redraws as the drag moves.
private struct BrowserFolderCardDropHighlight: View {
    let state: BrowserSidebarReorderState
    let folderID: UUID
    let cornerRadius: CGFloat

    var body: some View {
        if state.picture.isTargetedFolder(folderID), state.lift != nil {
            BrowserFolderNestDropHighlight.Outline(cornerRadius: cornerRadius)
                .transition(.opacity)
        }
    }
}
