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

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: CrestRadius.panel, style: .continuous)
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
            // The footer draws over its room, so what it says while a piece
            // is carried never lays the tray's sections out again.
            Color.clear.frame(height: BrowserLayoutEditorTrayFooter.height)
        }
        .padding(20)
        .overlay(alignment: .bottom) {
            BrowserLayoutEditorTrayFooter(session: session).padding(20)
        }
        .background {
            CrestSurfaceLayer(shape: shape)
                .overlay { shape.strokeBorder(CrestBrandTheme.line, lineWidth: CrestLayout.hairline) }
        }
        .overlay { BrowserLayoutEditorTrayWash(session: session, shape: shape) }
        .crestElevation(.panel)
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
        let placed = session.shown.map { BrowserLayoutPlan(editing: $0) }
        return LazyVGrid(columns: Self.columns, spacing: Self.tileSpacing) {
            ForEach(kinds, id: \.tag) { kind in
                BrowserLayoutEditorComponentTile(
                    kind: kind, isPlaced: placed?.places(kind) ?? false, session: session, pieces: pieces,
                    editor: editor)
            }
        }
    }

    // MARK: - Actions - Reading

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
            && lhs.pieces.plan.primary?.edge == rhs.pieces.plan.primary?.edge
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
                    .overlay { shape.strokeBorder(CrestColor.selectedBorder, lineWidth: 1.5) }
            }
        }
        .allowsHitTesting(false)
        .animation(CrestMotion.hover.unlessReducingMotion(reduceMotion), value: isTaking)
    }
}

/// The line under the tray's sections: what a drag would do, or how to
/// start one.
private struct BrowserLayoutEditorTrayFooter: View {
    /// The footer's one line.
    static let height: CGFloat = 20

    let session: BrowserLayoutEditorSession

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if let message = session.message {
                Label(message, systemImage: "info.circle")
            } else if let status = session.status {
                if Self.takesDraggedPiece(in: session) {
                    Label("Release to remove \(Text(status.piece.kind.title))", systemImage: "tray.and.arrow.down")
                } else if Self.places(status.piece, in: session) {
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
        .lineLimit(1)
        .truncationMode(.tail)
        // One height whatever it says, so a drag that changes it never lays
        // the tray's sections out again.
        .frame(maxWidth: .infinity, minHeight: Self.height, maxHeight: Self.height, alignment: .leading)
        .transition(.opacity)
        .animation(CrestMotion.collection.unlessReducingMotion(reduceMotion), value: session.message)
    }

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
