import SwiftUI

/// The buttons of the system's own column while its window is being arranged.
/// The system draws its items and takes every touch on them, so nothing could
/// be picked up there; Crest draws them itself in the same place instead, for
/// as long as the editor is open.
struct MobileLayoutEditorColumn: View {
    // MARK: - Variables

    let column: TouchColumnPlacement
    let ground: MobileLayoutGround
    let context: MobileLayoutPieceContext

    // MARK: - Actions - Drawing

    var body: some View {
        let room = ground.room(of: column.edge)
        let isLeading = room.minX <= 0
        VStack(spacing: 0) {
            group(column.upper)
            Spacer(minLength: MobileSystemColumn.groupGap)
            group(column.lower)
        }
        .padding(.top, MobileSystemColumn.openTop)
        .padding(.bottom, MobileSystemColumn.openBottom)
        .padding(isLeading ? .trailing : .leading, MobileSystemColumn.pageInset)
        .frame(width: room.width, height: room.height, alignment: isLeading ? .trailing : .leading)
        .position(x: room.midX, y: room.midY)
        .allowsHitTesting(false)
    }

    @ViewBuilder private func group(_ pieces: [LayoutPiece]) -> some View {
        let buttons = pieces.filter(\.isColumnButton)
        if !buttons.isEmpty {
            VStack(spacing: MobileSystemColumn.buttonGap) {
                ForEach(buttons) { piece in
                    MobileLayoutPieceView(piece: piece, form: .column, context: context)
                        .labelStyle(.iconOnly)
                        .buttonStyle(.plain)
                        .font(.system(size: MobileSystemColumn.glyph))
                        .frame(width: MobileSystemColumn.button, height: MobileSystemColumn.button)
                        .modifier(
                            MobileLayoutPieceEditing(
                                piece: piece, session: context.model.windowLayout.editing,
                                cornerRadius: MobileSystemColumn.button / 2))
                }
            }
            .background { Color.clear.crestGlass(in: .capsule) }
        }
    }
}
