import SwiftUI

/// The layout editor's tray, resting where the page is: Undo, Redo, the
/// default layout and Done along its top, then the presets, each drawn as
/// the window it makes, and every component, drawn as it looks, to drag out
/// onto an edge or click to add. A piece dragged back onto it leaves the
/// layout.
struct BrowserLayoutEditorTray: View {
    // MARK: - Static Variables

    /// The narrowest a tile gets. Presets and components share the columns,
    /// so the two sections line up.
    private static let tileWidth: CGFloat = 138
    /// The room between tiles.
    private static let tileSpacing: CGFloat = 10

    private static var columns: [GridItem] {
        [GridItem(.adaptive(minimum: tileWidth), spacing: tileSpacing)]
    }

    // MARK: - Variables

    let model: BrowserRootModel
    let session: BrowserLayoutEditorSession
    /// What the components' pictures draw from.
    let pieces: BrowserLayoutPieceContext
    /// The editor a component is dragged out into, or nil while the layout
    /// takes no changes.
    let editor: BrowserLayoutEditorContext?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: CrestRadius.panel, style: .continuous)
    }

    /// Whether a piece of the layout is held over the tray, which takes it out.
    private var takesDraggedPiece: Bool {
        session.drag?.target == .tray && session.drag.map { placesPiece($0.piece) } == true
    }

    // MARK: - Actions - Presentation

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            if session.takesChanges {
                // The tray is as tall as what it holds, and scrolls only
                // where the window is too short for it.
                ViewThatFits(in: .vertical) {
                    sections
                    ScrollView(.vertical) { sections }
                        .scrollIndicators(.automatic)
                }
            } else {
                Text(readOnlyCaption)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            footer
        }
        .padding(20)
        .background {
            CrestSurfaceLayer(shape: shape)
                .overlay { shape.strokeBorder(CrestBrandTheme.line, lineWidth: CrestLayout.hairline) }
        }
        .overlay {
            if takesDraggedPiece {
                shape
                    .fill(CrestColor.hover)
                    .overlay { shape.strokeBorder(CrestColor.selectedBorder, lineWidth: 1.5) }
                    .allowsHitTesting(false)
            }
        }
        .crestElevation(.panel)
        .animation(CrestMotion.hover.unlessReducingMotion(reduceMotion), value: takesDraggedPiece)
        .animation(CrestMotion.collection.unlessReducingMotion(reduceMotion), value: session.message)
    }

    private var sections: some View {
        VStack(alignment: .leading, spacing: 20) {
            section("Presets") { presets }
            section("Components") { components }
        }
        .padding(.bottom, 4)
    }

    // MARK: - Actions - Header

    private var header: some View {
        HStack(spacing: 6) {
            Text("Customize Layout")
                .font(.title3.weight(.semibold))
                .lineLimit(1)
                .layoutPriority(1)
            Spacer(minLength: 8)
            glyph("Undo", systemImage: "arrow.uturn.backward", isEnabled: session.canUndo, action: session.undo)
                .keyboardShortcut("z", modifiers: .command)
            glyph("Redo", systemImage: "arrow.uturn.forward", isEnabled: session.canRedo, action: session.redo)
                .keyboardShortcut("z", modifiers: [.command, .shift])
            ViewThatFits(in: .horizontal) {
                defaultLayoutButton.labelStyle(.titleOnly)
                defaultLayoutButton.labelStyle(.iconOnly)
            }
            Button("Done") { model.chrome.closeLayoutEditor() }
                .buttonStyle(.crestPrimary)
                .keyboardShortcut(.defaultAction)
                .fixedSize()
        }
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

    private func section(_ title: LocalizedStringResource, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            content()
        }
    }

    /// The presets in one row across the tray where they fit, and in the
    /// components' columns where they don't.
    private var presets: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Self.tileSpacing) {
                ForEach(LayoutPreset.all, id: \.tag) { preset in
                    presetCard(preset)
                        .frame(minWidth: Self.tileWidth, maxWidth: .infinity)
                }
            }
            LazyVGrid(columns: Self.columns, spacing: Self.tileSpacing) {
                ForEach(LayoutPreset.all, id: \.tag, content: presetCard)
            }
        }
    }

    private func presetCard(_ preset: LayoutPreset) -> some View {
        CrestSelectableCard(
            isSelected: false, accessibilityLabel: Text(preset.title), density: .compact,
            action: { session.apply(preset) }
        ) {
            VStack(spacing: 6) {
                if let layout = session.layout(of: preset) {
                    BrowserLayoutPresetDiagram(layout: layout)
                        .frame(height: 64)
                }
                Text(preset.title)
                    .font(.caption.weight(.medium))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
        }
        .help(Text(preset.note))
    }

    private var components: some View {
        LazyVGrid(columns: Self.columns, spacing: Self.tileSpacing) {
            ForEach(kinds, id: \.tag) { kind in
                BrowserLayoutEditorComponentTile(
                    kind: kind, isPlaced: places(kind), session: session, pieces: pieces, editor: editor)
            }
        }
    }

    private var footer: some View {
        Group {
            if let message = session.message {
                Label(message, systemImage: "info.circle")
            } else if let drag = session.drag {
                if takesDraggedPiece {
                    Label("Release to remove \(Text(drag.piece.kind.title))", systemImage: "tray.and.arrow.down")
                } else if placesPiece(drag.piece) {
                    Label("Drop it here to remove it", systemImage: "tray.and.arrow.down")
                } else {
                    Label("Drop it on an edge, or between pieces", systemImage: "hand.point.up.left")
                }
            } else {
                Label("Drag a component onto an edge. Drag a piece back here to remove it.", systemImage: "hand.draw")
            }
        }
        .font(.callout)
        .foregroundStyle(.secondary)
        .lineLimit(2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .transition(.opacity)
    }

    // MARK: - Actions - Reading

    /// Every kind a person may place, in the core's order. The window's
    /// buttons are always placed and stay where the window keeps them.
    private var kinds: [LayoutPieceKind] {
        LayoutPieceKind.all.filter { $0 != .windowButtons }
    }

    private func places(_ kind: LayoutPieceKind) -> Bool {
        session.shown.map { BrowserLayoutPlan(editing: $0).places(kind) } ?? false
    }

    /// Whether the layout the core holds places `piece` itself.
    private func placesPiece(_ piece: LayoutPiece) -> Bool {
        guard let shown = session.shown else { return false }
        return BrowserLayoutEdit.removing(piece.id, from: shown).piece != nil
    }

    private var readOnlyCaption: LocalizedStringResource {
        if session.shown?.isReadOnly == true {
            return "A newer version of Crest arranged this layout, so it can’t be changed here."
        }
        return "This layout can’t be changed any more."
    }
}
