import SwiftUI

/// The layout editor's controls, standing straight on the page's place in
/// the Space's colours: Undo, Redo, the default layout and Done along the
/// top; down the left the presets, each drawn as a small window of the
/// layout it makes, the components in their groups and the commands, which
/// a search narrows, each a piece as the canvas draws it, to drag out onto
/// an edge, click to add, or drag a piece back onto to remove; past a
/// hairline, the column that holds the settings of what is picked. Where the
/// page's place is too narrow for both, a switch turns between the
/// components and the settings.
struct BrowserLayoutEditorTray: View {
    // MARK: - Static Variables

    /// The kinds a person places, each beside its kin, the Library's own
    /// buttons together, and any kind a later core adds after them, as
    /// their renderers group them. The window's buttons are always placed
    /// and stay where the window keeps them.
    static let offered: [LayoutPieceKind] = {
        let ordered: [LayoutPieceKind] = [
            .addressField, .pinnedExtensions, .openTabs, .pinnedTabs, .spaceSwitcher, .spaceSelector, .widgets,
            .flexibleSpace, .back, .forward, .reload, .sidebarButton, .siteControls, .copyLink, .share, .newTab,
            .library, .archive, .history, .downloads, .spaceManager, .extensions,
        ]
        let kinds = ordered + LayoutPieceKind.all.filter { !ordered.contains($0) }
        return kinds.filter { BrowserLayoutComponentRegistry.traySection(of: $0) != nil }
    }()

    /// The most components across, and the most commands.
    private static let mostComponents = 4
    private static let mostCommands = 8
    /// The narrowest a preset gets, and how tall it stands for its width,
    /// a window's proportions.
    private static let presetWidth: CGFloat = 120
    private static let presetAspect: CGFloat = 0.625
    /// The room between tiles.
    private static let tileSpacing: CGFloat = 10
    /// How tall the header's row stands, and the room under it.
    private static let headerHeight: CGFloat = 36
    private static let headerGap: CGFloat = 36
    /// The room between the components and the settings column, the
    /// hairline in its middle.
    private static let columnGap: CGFloat = 32
    /// The narrowest the left column gets beside the settings column; any
    /// narrower and the two take turns.
    private static let leastLeft: CGFloat = 434
    /// How far a component's check reaches past its tile's corner.
    static let badgeReach: CGFloat = 6
    /// How tall the fade is where a column scrolls on.
    private static let fade: CGFloat = 16

    // MARK: - Variables

    let model: BrowserRootModel
    let session: BrowserLayoutEditorSession
    /// What the components' pictures draw from.
    let pieces: BrowserLayoutPieceContext
    /// The editor a component is dragged out into, or nil while the layout
    /// takes no changes.
    let editor: BrowserLayoutEditorContext?
    /// The room the controls stand in.
    let room: CGSize
    /// How each component stands down a sidebar, which its tile shows
    /// beside it across a bar.
    let samples: BrowserLayoutComponentSamples

    /// Whether the settings stand in the components' place, where the two
    /// take turns.
    @State private var showsSettings = false
    /// What the commands are narrowed to.
    @State private var commandSearch = ""
    /// Whether the header asks before the layout goes back to the default.
    @State private var confirmsReset = false

    /// Whether the page's place is too narrow for both columns.
    private var takesTurns: Bool {
        room.width < Self.leastLeft + Self.columnGap + BrowserLayoutEditorSettingsColumn.width
    }

    /// How wide the presets and components stand.
    private var leftWidth: CGFloat {
        takesTurns ? room.width : room.width - Self.columnGap - BrowserLayoutEditorSettingsColumn.width
    }

    // MARK: - Actions - Presentation

    var body: some View {
        VStack(alignment: .leading, spacing: Self.headerGap) {
            header
                .frame(height: Self.headerHeight)
            if session.takesChanges {
                if takesTurns {
                    turns
                } else {
                    HStack(alignment: .top, spacing: 0) {
                        left
                            .frame(width: leftWidth)
                        Rectangle()
                            .fill(CrestColor.subtleBorder)
                            .frame(width: CrestLayout.hairline)
                            .frame(width: Self.columnGap)
                            .padding(.bottom, Self.fade)
                        scrolling { BrowserLayoutEditorSettingsColumn(model: model, session: session) }
                            .frame(width: BrowserLayoutEditorSettingsColumn.width)
                    }
                }
            } else {
                Text(readOnlyCaption)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(width: room.width, height: room.height, alignment: .topLeading)
        .background { BrowserLayoutEditorTrayWash(session: session) }
        // Picking something turns to its settings, and clicking the empty
        // canvas turns back.
        .onChange(of: session.selected) { _, selected in
            showsSettings = selected != nil
        }
    }

    /// The presets, the components and the commands, scrolling where the
    /// place is short.
    private var left: some View {
        scrolling(isCanvas: true) { catalog }
    }

    /// A switch between the components and the settings, which take turns
    /// in the place under it.
    private var turns: some View {
        VStack(alignment: .leading, spacing: CrestSpacing.extraLarge) {
            Picker("Show", selection: $showsSettings) {
                Text("Components").tag(false)
                Text(selectionTitle).tag(true)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .controlSize(.large)
            .fixedSize()
            if showsSettings {
                scrolling { BrowserLayoutEditorSettingsColumn(model: model, session: session) }
            } else {
                scrolling(isCanvas: true) { catalog }
            }
        }
    }

    /// The presets, then the components in their groups, then the
    /// commands.
    private var catalog: some View {
        VStack(alignment: .leading, spacing: CrestSpacing.extraLarge) {
            section {
                Text("Presets").crestCapsLabel()
            } content: {
                presets
            }
            section {
                // The hint stands beside the title, or under it where the
                // column is narrow.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: CrestSpacing.small) {
                        Text("Components").crestCapsLabel()
                        BrowserLayoutEditorTrayStatus(session: session)
                    }
                    VStack(alignment: .leading, spacing: CrestSpacing.extraSmall) {
                        Text("Components").crestCapsLabel()
                        BrowserLayoutEditorTrayStatus(session: session)
                    }
                }
            } content: {
                components
            }
            section {
                HStack(spacing: CrestSpacing.medium) {
                    Text(BrowserLayoutTraySection.commands.title).crestCapsLabel()
                    Spacer(minLength: 0)
                    CrestSearchField("Search Commands", text: $commandSearch)
                        .frame(maxWidth: 220)
                }
            } content: {
                commands
            }
        }
    }

    /// `content`, scrolling where the place is short and fading where it
    /// goes on. Where it is part of the canvas, a click on its empty room
    /// lets go of what is picked, as one on the rest of the canvas does.
    private func scrolling(isCanvas: Bool = false, @ViewBuilder _ content: () -> some View) -> some View {
        let content = content()
        return GeometryReader { proxy in
            ScrollView(.vertical) {
                content
                    // Room for the checks over the tiles' corners.
                    .padding(Self.badgeReach)
                    .frame(
                        maxWidth: .infinity, minHeight: max(0, proxy.size.height - Self.fade), alignment: .topLeading
                    )
                    .background {
                        if isCanvas { BrowserLayoutEditorEmptyCanvas(session: session) }
                    }
            }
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

    /// What the settings are of, in the switch where they take turns.
    private var selectionTitle: LocalizedStringResource {
        guard let shown = session.shown else { return "This Layout" }
        switch session.selected {
        case .piece(let id): return BrowserLayoutEdit.place(of: id, in: shown)?.piece.kind.title ?? "This Layout"
        case .region(let edge): return edge.title
        case .corner(let corner): return corner.title
        case nil: return "This Layout"
        }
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
            HStack(spacing: 6) {
                title
                Spacer(minLength: 8)
                buttons(defaultLabel: .iconOnly, pairSpacing: 0)
            }
        }
    }

    private var title: some View {
        Text("Customize Layout")
            .font(.title.weight(.semibold))
            .lineLimit(1)
            .fixedSize()
    }

    /// Undo and Redo, `pairSpacing` apart, the default layout's button
    /// labelled `defaultLabel`, and Done.
    @ViewBuilder
    private func buttons(defaultLabel: some LabelStyle, pairSpacing: CGFloat = 6) -> some View {
        if confirmsReset {
            resetConfirmation
        } else {
            undoRedo(pairSpacing: pairSpacing)
            defaultLayoutButton.labelStyle(defaultLabel)
        }
        Button("Done") { model.chrome.closeLayoutEditor() }
            .buttonStyle(.crestPrimary)
            .keyboardShortcut(.defaultAction)
            .fixedSize()
    }

    private func undoRedo(pairSpacing: CGFloat) -> some View {
        HStack(spacing: pairSpacing) {
            glyph("Undo", systemImage: "arrow.uturn.backward", isEnabled: session.canUndo, action: session.undo)
                .keyboardShortcut("z", modifiers: .command)
            glyph("Redo", systemImage: "arrow.uturn.forward", isEnabled: session.canRedo, action: session.redo)
                .keyboardShortcut("z", modifiers: [.command, .shift])
        }
    }

    /// Asks before the layout goes back to the default, in the header's
    /// place, which Undo brings back after.
    private var resetConfirmation: some View {
        HStack(spacing: 6) {
            Text("Replace it with the default layout?")
                .font(.callout)
                .lineLimit(1)
                .fixedSize()
            Button("Cancel") { withAnimation(CrestMotion.styleChange) { confirmsReset = false } }
                .buttonStyle(.crestSecondary)
                .keyboardShortcut(.cancelAction)
                .fixedSize()
            Button("Reset") {
                session.reset()
                withAnimation(CrestMotion.styleChange) { confirmsReset = false }
            }
            .buttonStyle(.crestDestructive(tint: CrestColor.danger))
            .fixedSize()
        }
    }

    private var defaultLayoutButton: some View {
        Button {
            withAnimation(CrestMotion.styleChange) { confirmsReset = true }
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

    /// Every preset in even rows across the left column, all in one where
    /// they fit, each a small window, the one the layout matches ringed.
    private var presets: some View {
        let shown = session.shown.map(BrowserLayoutArrangement.init)
        let space = model.browser.shownSpace
        let presets = LayoutPreset.all
        // In even rows, so no preset stands alone under the rest.
        let fit = Self.columns(across: leftWidth, least: Self.presetWidth, most: presets.count)
        let columns = (1...fit).reversed().first { presets.count.isMultiple(of: $0) && 2 * $0 > fit } ?? fit
        let width = Self.width(of: columns, across: leftWidth)
        return Grid(horizontalSpacing: Self.tileSpacing, verticalSpacing: Self.tileSpacing) {
            ForEach(Array(stride(from: 0, to: presets.count, by: columns)), id: \.self) { start in
                GridRow(alignment: .top) {
                    ForEach(presets[start..<min(start + columns, presets.count)], id: \.tag) { preset in
                        let layout = session.layout(of: preset)
                        BrowserLayoutEditorPresetButton(
                            preset: preset, layout: layout, space: space, height: width * Self.presetAspect,
                            isCurrent: shown != nil && layout.map(BrowserLayoutArrangement.init) == shown,
                            apply: { session.apply(preset) })
                    }
                }
            }
        }
    }

    /// Every component, in its group under the group's name, the groups
    /// side by side across the left column as far as their tiles fit, so
    /// the tiles fill it as the commands do.
    private var components: some View {
        let groups = BrowserLayoutTraySection.components.map { ($0, $0.kinds(of: Self.offered)) }
            .filter { !$0.1.isEmpty }
        let least = groups.map(\.0.tileWidth).max() ?? 0
        let fit = Self.columns(across: leftWidth, least: least, most: Self.mostComponents)
        // Whole groups to a row, so no row ends in an empty column.
        let span = min(fit, groups.map(\.1.count).max() ?? 1)
        let columns = max(span, fit - fit % span)
        let width = Self.width(of: columns, across: leftWidth)
        return VStack(alignment: .leading, spacing: CrestSpacing.large) {
            ForEach(Self.rows(of: groups.map(\.1.count), across: columns), id: \.self) { row in
                HStack(alignment: .top, spacing: Self.tileSpacing) {
                    ForEach(row, id: \.self) { index in
                        let (group, kinds) = groups[index]
                        VStack(alignment: .leading, spacing: CrestSpacing.small) {
                            Text(group.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.secondary)
                            tiles(kinds, columns: min(kinds.count, columns), width: width, samples: samples)
                        }
                    }
                }
            }
        }
    }

    /// The commands the search finds, each a button as the canvas draws it.
    @ViewBuilder private var commands: some View {
        let commands = BrowserLayoutTraySection.commands
        let kinds = commands.kinds(of: Self.offered, matching: commandSearch)
        if kinds.isEmpty {
            Text("No Commands Found")
                .font(.callout)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, minHeight: BrowserLayoutEditorComponentTile.pictureHeight)
        } else {
            let columns = Self.columns(across: leftWidth, least: commands.tileWidth, most: Self.mostCommands)
            tiles(kinds, columns: columns, width: Self.width(of: columns, across: leftWidth))
        }
    }

    /// `kinds` in rows `columns` across, each tile `width` wide, showing each
    /// down a sidebar too where `samples` say how.
    private func tiles(
        _ kinds: [LayoutPieceKind], columns: Int, width: CGFloat, samples: BrowserLayoutComponentSamples? = nil
    ) -> some View {
        let placed = session.shown.map { BrowserLayoutPlan(editing: $0) }
        return Grid(alignment: .topLeading, horizontalSpacing: Self.tileSpacing, verticalSpacing: Self.tileSpacing) {
            ForEach(Array(stride(from: 0, to: kinds.count, by: columns)), id: \.self) { start in
                GridRow {
                    ForEach(kinds[start..<min(start + columns, kinds.count)], id: \.tag) { kind in
                        BrowserLayoutEditorComponentTile(
                            kind: kind, isPlaced: placed?.places(kind) ?? false, session: session,
                            pieces: pieces, editor: editor, width: width, samples: samples
                        )
                        .equatable()
                    }
                }
            }
        }
    }

    // MARK: - Actions - Reading

    /// How many things at least `least` wide fit across `across` points,
    /// up to `most`.
    private static func columns(across: CGFloat, least: CGFloat, most: Int) -> Int {
        max(1, min(most, Int((across + Self.tileSpacing) / (least + Self.tileSpacing))))
    }

    /// How wide each of `columns` things stands across `across` points.
    private static func width(of columns: Int, across: CGFloat) -> CGFloat {
        max(0, (across - CGFloat(columns - 1) * Self.tileSpacing) / CGFloat(columns))
    }

    /// Groups `counts` things large, by their order, in rows `columns`
    /// across: each row the groups that fit it whole, a group wider than a
    /// row on its own.
    private static func rows(of counts: [Int], across columns: Int) -> [[Int]] {
        var rows: [[Int]] = []
        var used = columns
        for (index, count) in counts.enumerated() {
            let span = min(count, columns)
            if used + span > columns {
                rows.append([])
                used = 0
            }
            rows[rows.count - 1].append(index)
            used += span
        }
        return rows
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

/// One preset in the tray: the window it makes, in a window's proportions
/// on the Space's colours, ringed in the accent while the layout matches
/// it, and its name.
private struct BrowserLayoutEditorPresetButton: View {
    // MARK: - Static Variables

    private static let ringWidth: CGFloat = 1.5

    // MARK: - Variables

    let preset: LayoutPreset
    let layout: DeviceLayout?
    let space: SpaceModel?
    /// How tall the window stands.
    let height: CGFloat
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
                .frame(height: height)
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

/// The wash under the editor's controls while a piece of the layout is held
/// over them, which takes the piece out.
private struct BrowserLayoutEditorTrayWash: View {
    /// How far past the controls the wash reaches.
    private static let reach: CGFloat = CrestSpacing.medium

    let session: BrowserLayoutEditorSession

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: CrestRadius.panel, style: .continuous)
    }

    var body: some View {
        let isTaking = BrowserLayoutEditorTrayStatus.takesDraggedPiece(in: session)
        ZStack {
            if isTaking {
                shape
                    .fill(CrestColor.hover)
                    .overlay { shape.strokeBorder(CrestColor.selectedBorder, lineWidth: 1.5) }
            }
        }
        .padding(-Self.reach)
        .allowsHitTesting(false)
        .animation(CrestMotion.hover.unlessReducingMotion(reduceMotion), value: isTaking)
    }
}

/// The line beside the components that says what a drag would do, how to
/// start one, or what the core last refused.
private struct BrowserLayoutEditorTrayStatus: View {
    let session: BrowserLayoutEditorSession

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
                Text("Drag onto an edge, or back here to remove")
            }
        }
        .font(.caption)
        .foregroundStyle(isTaking ? .primary : .secondary)
        .lineLimit(1)
        .truncationMode(.tail)
        .animation(CrestMotion.collection.unlessReducingMotion(reduceMotion), value: session.message)
    }

    // MARK: - Actions - Reading

    /// Whether a piece of the layout is held over the editor's controls,
    /// which take it out.
    static func takesDraggedPiece(in session: BrowserLayoutEditorSession) -> Bool {
        guard let status = session.status, status.target == .tray else { return false }
        return places(status.piece, in: session)
    }

    /// Whether the layout the core holds places `piece` itself.
    private static func places(_ piece: LayoutPiece, in session: BrowserLayoutEditorSession) -> Bool {
        guard let shown = session.shown else { return false }
        return BrowserLayoutEdit.holds(piece.id, in: shown)
    }
}
