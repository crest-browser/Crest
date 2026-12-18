import SwiftUI

/// The layout editor's tray, filling the page's place on Crest's flyout
/// surface: Undo, Redo, the default layout and Done along its top, then the
/// presets in one row, each drawn as the window it makes, and every
/// component as a live picture on the Space's colours, to drag out onto an
/// edge or click to add. Along its foot, the strip a piece is dropped on to
/// leave the layout, which says what a drag would do.
struct BrowserLayoutEditorTray: View {
    // MARK: - Static Variables

    /// The narrowest a component's tile gets, and the widest the tray
    /// draws it while there's room to spare.
    private static let tileWidth: CGFloat = 120
    private static let widestTile: CGFloat = 176
    /// The most components across the tray.
    private static let mostColumns = 6
    /// The narrowest a preset gets.
    private static let presetWidth: CGFloat = 64
    /// The room between tiles.
    private static let tileSpacing: CGFloat = 10
    /// The room round the tray's content, inside its edge, and inside a
    /// tray narrower than `roomy`, where its buttons need the room.
    private static let roomyInset: CGFloat = CrestSpacing.extraLarge
    private static let tightInset: CGFloat = CrestSpacing.medium
    private static let roomy: CGFloat = 300
    /// The narrowest the tray gets while its place is wider: room for its
    /// title and every button beside it.
    private static let narrowest: CGFloat = 460
    /// How far a component's check reaches past its tile's corner.
    static let badgeReach: CGFloat = 6
    /// How tall the fade is where the components scroll on.
    private static let fade: CGFloat = 16

    // MARK: - Variables

    let model: BrowserRootModel
    let session: BrowserLayoutEditorSession
    /// What the components' pictures draw from.
    let pieces: BrowserLayoutPieceContext
    /// The editor a component is dragged out into, or nil while the layout
    /// takes no changes.
    let editor: BrowserLayoutEditorContext?
    /// The width of the page's place the tray stands in, which it never
    /// draws past.
    let room: CGFloat

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: CrestRadius.panel, style: .continuous)
    }

    // MARK: - Actions - Presentation

    var body: some View {
        VStack(alignment: .leading, spacing: CrestSpacing.large) {
            header
            if session.takesChanges {
                VStack(spacing: CrestSpacing.extraLarge) {
                    // The card stands as tall as what it holds, and scrolls
                    // only where the page is shorter, fading where it goes
                    // on, with the strip a piece goes back to always below.
                    ViewThatFits(in: .vertical) {
                        sections
                        ScrollView(.vertical) {
                            sections
                                // Room for the checks over the tiles' corners.
                                .padding(Self.badgeReach)
                        }
                        .contentMargins(.bottom, Self.fade, for: .scrollContent)
                        .scrollBounceBehavior(.basedOnSize)
                        .scrollIndicators(.automatic)
                        .mask {
                            VStack(spacing: 0) {
                                Color.black
                                LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                                    .frame(height: Self.fade)
                            }
                        }
                        .padding(-Self.badgeReach)
                    }
                    BrowserLayoutEditorTrayFooter(session: session)
                }
            } else {
                Text(readOnlyCaption)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .padding(inset)
        .frame(width: width)
        .overlay { BrowserLayoutEditorTrayWash(session: session, shape: shape) }
        .crestFloatingFlyoutStyle(in: shape)
        .crestElevation(.panel)
    }

    /// The presets and the components.
    private var sections: some View {
        VStack(alignment: .leading, spacing: CrestSpacing.extraLarge) {
            section {
                Text("Presets").crestCapsLabel()
            } content: {
                presets
            }
            section {
                // The hint stands beside the title, or under it where the
                // tray is narrow.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: CrestSpacing.small) {
                        Text("Components").crestCapsLabel()
                        componentsHint
                    }
                    VStack(alignment: .leading, spacing: CrestSpacing.extraSmall) {
                        Text("Components").crestCapsLabel()
                        componentsHint
                    }
                }
            } content: {
                components
            }
        }
    }

    private var componentsHint: some View {
        Text("Drag onto an edge, or back here to remove")
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .minimumScaleFactor(0.9)
    }

    // MARK: - Actions - Header

    /// The title and the buttons beside it, or under it where they don't
    /// fit beside it.
    private var header: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) {
                title
                Spacer(minLength: 8)
                buttons(defaultLabel: .titleOnly)
            }
            // Under the title, the default layout keeps its name, so its
            // symbol stands beside Undo and Redo only where nothing else fits.
            VStack(alignment: .leading, spacing: CrestSpacing.medium) {
                title
                HStack(spacing: 4) {
                    Spacer(minLength: 0)
                    buttons(defaultLabel: .titleOnly, pairSpacing: 0)
                }
            }
            VStack(alignment: .leading, spacing: CrestSpacing.medium) {
                title
                HStack(spacing: 4) {
                    Spacer(minLength: 0)
                    buttons(defaultLabel: .iconOnly, pairSpacing: 0)
                }
            }
        }
    }

    private var title: some View {
        Text("Customize Layout")
            .font(.title3.weight(.semibold))
            .lineLimit(1)
            .fixedSize()
    }

    /// Undo and Redo, `pairSpacing` apart, the default layout's button
    /// labelled `defaultLabel`, and Done.
    @ViewBuilder
    private func buttons(defaultLabel: some LabelStyle, pairSpacing: CGFloat = 6) -> some View {
        HStack(spacing: pairSpacing) {
            glyph("Undo", systemImage: "arrow.uturn.backward", isEnabled: session.canUndo, action: session.undo)
                .keyboardShortcut("z", modifiers: .command)
            glyph("Redo", systemImage: "arrow.uturn.forward", isEnabled: session.canRedo, action: session.redo)
                .keyboardShortcut("z", modifiers: [.command, .shift])
        }
        defaultLayoutButton.labelStyle(defaultLabel)
        Button("Done") { model.chrome.closeLayoutEditor() }
            .buttonStyle(.crestPrimary)
            .keyboardShortcut(.defaultAction)
            .fixedSize()
    }

    private var defaultLayoutButton: some View {
        Button {
            session.reset()
        } label: {
            Label("Default Layout", systemImage: "arrow.counterclockwise")
        }
        .buttonStyle(.crestSecondary)
        .help(Text("Default Layout"))
        .disabled(session.shown?.isCustomized != true || !session.takesChanges)
        .fixedSize()
    }

    private func glyph(
        _ title: LocalizedStringResource, systemImage: String, isEnabled: Bool, action: @escaping () -> Void
    ) -> some View {
        Button(String(localized: title), systemImage: systemImage, action: action)
            .labelStyle(.iconOnly)
            .buttonStyle(CrestChromeButtonStyle())
            .help(Text(title))
            .disabled(!isEnabled || !session.takesChanges)
    }

    // MARK: - Actions - Sections

    private func section(
        @ViewBuilder title: () -> some View, @ViewBuilder content: () -> some View
    ) -> some View {
        VStack(alignment: .leading, spacing: CrestSpacing.small + 2) {
            title()
            content()
        }
    }

    /// Every preset in even rows across the tray, all in one where they
    /// fit, the one the layout matches ringed.
    private var presets: some View {
        let shown = session.shown.map(BrowserLayoutArrangement.init)
        let space = model.browser.shownSpace
        let presets = LayoutPreset.all
        // In even rows, so no preset stands alone under the rest.
        let fit = Self.columns(across: width - 2 * inset, least: Self.presetWidth, most: presets.count)
        let columns = (1...fit).reversed().first { presets.count.isMultiple(of: $0) && 2 * $0 > fit } ?? fit
        return Grid(horizontalSpacing: Self.tileSpacing, verticalSpacing: Self.tileSpacing) {
            ForEach(Array(stride(from: 0, to: presets.count, by: columns)), id: \.self) { start in
                GridRow(alignment: .top) {
                    ForEach(presets[start..<min(start + columns, presets.count)], id: \.tag) { preset in
                        let layout = session.layout(of: preset)
                        BrowserLayoutEditorPresetButton(
                            preset: preset, layout: layout, space: space,
                            isCurrent: shown != nil && layout.map(BrowserLayoutArrangement.init) == shown,
                            apply: { session.apply(preset) })
                    }
                }
            }
        }
    }

    /// Every component in rows of the tray's columns, each a whole tile.
    private var components: some View {
        let placed = session.shown.map { BrowserLayoutPlan(editing: $0) }
        let kinds = kinds
        let columns = columns
        return Grid(horizontalSpacing: Self.tileSpacing, verticalSpacing: Self.tileSpacing) {
            ForEach(Array(stride(from: 0, to: kinds.count, by: columns)), id: \.self) { start in
                GridRow {
                    ForEach(kinds[start..<min(start + columns, kinds.count)], id: \.tag) { kind in
                        BrowserLayoutEditorComponentTile(
                            kind: kind, isPlaced: placed?.places(kind) ?? false, session: session,
                            pieces: pieces, editor: editor
                        )
                        .equatable()
                    }
                    // A short last row keeps its tiles the width of the
                    // rows above it.
                    ForEach(0..<max(0, start + columns - kinds.count), id: \.self) { _ in
                        Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                    }
                }
            }
        }
    }

    // MARK: - Actions - Reading

    private var inset: CGFloat {
        room < Self.roomy ? Self.tightInset : Self.roomyInset
    }

    /// How many components stand across the tray: as many as fit, so it
    /// stands as short as it can.
    private var columns: Int {
        Self.columns(across: room - 2 * inset, least: Self.tileWidth, most: Self.mostColumns)
    }

    /// How wide the tray stands: its place, narrowed to its tiles at their
    /// widest, though never so far its buttons crowd its title.
    private var width: CGFloat {
        let columns = CGFloat(columns)
        let tiles = columns * Self.widestTile + (columns - 1) * Self.tileSpacing + 2 * inset
        return min(room, max(tiles, Self.narrowest))
    }

    /// How many things at least `least` wide fit across `across` points,
    /// up to `most`.
    private static func columns(across: CGFloat, least: CGFloat, most: Int) -> Int {
        max(1, min(most, Int((across + Self.tileSpacing) / (least + Self.tileSpacing))))
    }

    /// Every kind a person may place, in the core's order. The window's
    /// buttons are always placed and stay where the window keeps them.
    private var kinds: [LayoutPieceKind] {
        LayoutPieceKind.all.filter { $0 != .windowButtons }
    }

    private var readOnlyCaption: LocalizedStringResource {
        if session.shown?.isReadOnly == true {
            return "A newer version of Crest arranged this layout, so it can’t be changed here."
        }
        return "This layout can’t be changed any more."
    }
}

extension BrowserLayoutEditorTray: @MainActor Equatable {
    /// The tray is equal to one over the same session, taking changes alike,
    /// as SwiftUI compares a view's inputs: carrying a piece, which redraws
    /// the editor round it for each place it would land, leaves the tray's
    /// presets and pictures alone, and what the tray reads of the session
    /// redraws it when that changes.
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.session === rhs.session && lhs.model === rhs.model && (lhs.editor == nil) == (rhs.editor == nil)
            && lhs.pieces.plan.primary?.edge == rhs.pieces.plan.primary?.edge && lhs.room == rhs.room
    }
}

/// One preset in the tray: the window it makes, on the Space's colours,
/// ringed in the accent while the layout matches it, and its name.
private struct BrowserLayoutEditorPresetButton: View {
    // MARK: - Static Variables

    private static let ringWidth: CGFloat = 1.5

    // MARK: - Variables

    let preset: LayoutPreset
    let layout: DeviceLayout?
    let space: SpaceModel?
    let isCurrent: Bool
    let apply: () -> Void

    @State private var isHovering = false

    private var well: RoundedRectangle {
        RoundedRectangle(cornerRadius: CrestRadius.compact, style: .continuous)
    }

    // MARK: - Actions - Presentation

    var body: some View {
        Button(action: apply) {
            VStack(spacing: 6) {
                Group {
                    if let layout {
                        BrowserLayoutPresetDiagram(layout: layout, space: space)
                    } else {
                        Color.clear
                    }
                }
                .padding(3)
                .frame(height: BrowserLayoutPresetDiagram.height)
                .background { well.fill(isHovering ? CrestColor.selection : CrestColor.chromeSurface) }
                .overlay {
                    if isCurrent { well.strokeBorder(CrestBrandTheme.accent, lineWidth: Self.ringWidth) }
                }
                Text(preset.title)
                    .font(.caption.weight(isCurrent ? .semibold : .medium))
                    .foregroundStyle(isCurrent ? .primary : .secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .animation(CrestMotion.hover, value: isHovering)
        .help(Text(preset.note))
        .accessibilityLabel(Text(preset.title))
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }
}

/// The wash over the tray while a piece of the layout is held over it,
/// which takes the piece out.
private struct BrowserLayoutEditorTrayWash: View {
    let session: BrowserLayoutEditorSession
    let shape: RoundedRectangle

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let isTaking = BrowserLayoutEditorTrayFooter.takesDraggedPiece(in: session)
        ZStack {
            if isTaking {
                shape
                    .fill(CrestColor.hover)
                    .overlay { shape.strokeBorder(CrestBrandTheme.accent, lineWidth: 1.5) }
            }
        }
        .allowsHitTesting(false)
        .animation(CrestMotion.hover.unlessReducingMotion(reduceMotion), value: isTaking)
    }
}

/// The strip along the tray's foot, a well a piece is dropped into to leave
/// the layout, saying what a drag would do, or how to start one. It keeps
/// one height whatever it says, so nothing above it lays out again while a
/// piece is carried.
private struct BrowserLayoutEditorTrayFooter: View {
    // MARK: - Static Variables

    static let height: CGFloat = 40

    // MARK: - Variables

    let session: BrowserLayoutEditorSession

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: CrestRadius.control, style: .continuous)
    }

    // MARK: - Actions - Presentation

    var body: some View {
        let isTaking = Self.takesDraggedPiece(in: session)
        Group {
            if let message = session.message {
                Label(message, systemImage: "info.circle")
            } else if let status = session.status {
                if isTaking {
                    Label("Release to remove \(Text(status.piece.kind.title))", systemImage: "tray.and.arrow.down")
                } else if Self.places(status.piece, in: session) {
                    Label("Drop it here to remove it", systemImage: "tray.and.arrow.down")
                } else {
                    Label("Drop it on an edge, or between pieces", systemImage: "hand.point.up.left")
                }
            } else {
                Label("Drop a piece here to take it out of the layout", systemImage: "tray.and.arrow.down")
            }
        }
        .font(.callout)
        .foregroundStyle(isTaking ? .primary : .secondary)
        .lineLimit(1)
        .truncationMode(.tail)
        .padding(.horizontal, CrestSpacing.medium)
        .frame(maxWidth: .infinity, minHeight: Self.height, maxHeight: Self.height)
        .background { shape.fill(isTaking ? CrestColor.selection : CrestBrandTheme.canvas) }
        .overlay { shape.strokeBorder(CrestBrandTheme.line, lineWidth: CrestLayout.hairline) }
        .animation(CrestMotion.collection.unlessReducingMotion(reduceMotion), value: session.message)
        .animation(CrestMotion.hover.unlessReducingMotion(reduceMotion), value: isTaking)
    }

    // MARK: - Actions - Reading

    /// Whether a piece of the layout is held over the tray, which takes it
    /// out.
    static func takesDraggedPiece(in session: BrowserLayoutEditorSession) -> Bool {
        guard let status = session.status, status.target == .tray else { return false }
        return places(status.piece, in: session)
    }

    /// Whether the layout the core holds places `piece` itself.
    private static func places(_ piece: LayoutPiece, in session: BrowserLayoutEditorSession) -> Bool {
        guard let shown = session.shown else { return false }
        return BrowserLayoutEdit.removing(piece.id, from: shown).piece != nil
    }
}
