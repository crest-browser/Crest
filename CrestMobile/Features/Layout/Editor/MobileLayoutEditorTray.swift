import SwiftUI

/// The card that stands where the page was while its window is being arranged:
/// the starting layouts, the pieces the layout can still take, and what the
/// picked one is.
struct MobileLayoutEditorTray: View {
    // MARK: - Static Variables

    private static let inset: CGFloat = 18
    private static let headerHeight: CGFloat = 48
    /// How wide a tile gets.
    private static let tiles: ClosedRange<CGFloat> = 84...108

    // MARK: - Variables

    let model: MobileWindowLayoutModel
    let ground: MobileLayoutGround
    let appearance: DeviceAppearance
    let space: SpaceModel?

    private var session: MobileLayoutEditorSession { model.editing }

    // MARK: - Actions - Drawing

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: CrestSpacing.extraLarge) {
                    MobileLayoutPresetRow(
                        model: model, appearance: appearance, space: space, window: ground.size,
                        columnAcross: ground.columnRunsAcross ? ground.placement.column?.edge : nil)
                    LazyVGrid(
                        columns: [
                            GridItem(
                                .adaptive(minimum: Self.tiles.lowerBound, maximum: Self.tiles.upperBound),
                                spacing: CrestSpacing.small, alignment: .top)
                        ],
                        spacing: CrestSpacing.large
                    ) {
                        ForEach(model.tray, id: \.self) { piece in
                            MobileLayoutEditorTile(piece: piece, session: session, ground: ground)
                                .transition(.scale(scale: CrestMotion.entranceScale).combined(with: .opacity))
                        }
                    }
                }
                .padding(.horizontal, Self.inset)
                .padding(.vertical, CrestSpacing.medium)
            }
            .scrollBounceBehavior(.basedOnSize)
            if session.carried == nil, let place = session.picked {
                MobileLayoutPieceAbout(place: place, model: model, appearance: appearance)
                    .padding(.horizontal, Self.inset)
                    .padding(.vertical, CrestSpacing.large)
                    .overlay(alignment: .top) { CrestBrandTheme.line.frame(height: CrestLayout.hairline) }
                    .id(place.piece.id)
                    .transition(.opacity)
            }
        }
        // The names have a fixed room each, so they grow only so far.
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .foregroundStyle(CrestBrandTheme.textDisplay)
        .environment(\.spaceChromeForeground, nil)
        .background(CrestBrandTheme.surface)
        .clipShape(.rect(cornerRadius: CrestRadius.card, style: .continuous))
        .crestElevation(.panel)
        .accessibilityElement(children: .contain)
        .accessibilityAction(.escape) { session.end() }
    }

    private var header: some View {
        let history = model.history
        return HStack(spacing: CrestSpacing.extraSmall) {
            MobileLayoutEditorTitle()
            Spacer(minLength: CrestSpacing.small)
            Button("Undo", systemImage: "arrow.uturn.backward") {
                CrestMotion.perform(.dragReorder) { model.undo() }
            }
            .keyboardShortcut("z", modifiers: .command)
            .disabled(!history.canUndo)
            Button("Redo", systemImage: "arrow.uturn.forward") {
                CrestMotion.perform(.dragReorder) { model.redo() }
            }
            .keyboardShortcut("z", modifiers: [.command, .shift])
            .disabled(!history.canRedo)
            Button("Done") { session.end() }
                .buttonStyle(.crestPrimary)
                .controlSize(.small)
                .keyboardShortcut(.cancelAction)
                .padding(.leading, CrestSpacing.small)
        }
        .labelStyle(.iconOnly)
        .font(CrestTypography.touchControlGlyph)
        .buttonStyle(CrestGlassButtonStyle(diameter: CrestLayout.minimumHitTarget, wearsGlass: false))
        .padding(.leading, Self.inset)
        .padding(.trailing, CrestSpacing.medium)
        .frame(height: Self.headerHeight)
        .padding(.top, CrestSpacing.small)
    }
}
