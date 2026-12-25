import SwiftUI

/// Takes every touch the tray and the grips don't, so nothing under it acts
/// while its window is being arranged.
struct MobileLayoutTouches: View {
    // MARK: - Variables

    let session: MobileLayoutEditorSession
    let ground: MobileLayoutGround

    // MARK: - Actions - Drawing

    var body: some View {
        Color.clear
            .contentShape(.rect)
            .onTapGesture(coordinateSpace: .global) { tap(at: ground.reading($0)) }
            .gesture(
                MobileLayoutCarry(
                    lift: { session.lift(at: ground.reading($0), on: ground) },
                    move: { session.carry(to: ground.reading($0)) }, drop: session.drop, cancel: session.cancel)
            )
            .accessibilityHidden(true)
    }

    // MARK: - Actions

    /// Over the system's column the badge gets no touch of its own.
    private func tap(at point: CGPoint) {
        if let picked = session.picked, MobileLayoutRemoveBadge.isPressed(at: point, in: session, on: ground) {
            session.remove(picked.piece.id)
        } else {
            session.pick(at: point, on: ground)
        }
    }
}

/// The part of `MobileLayoutTouches` over the system's column. The toolbar
/// that draws the column takes every touch there, even while it holds nothing,
/// so this goes over the whole of it.
struct MobileLayoutColumnTouches: View {
    // MARK: - Variables

    let session: MobileLayoutEditorSession

    // MARK: - Actions - Drawing

    var body: some View {
        GeometryReader { _ in
            if session.isActive, let ground = session.ground, let column = ground.placement.column,
                !ground.columnRunsAcross
            {
                let room = ground.room(of: column.edge)
                MobileLayoutTouches(session: session, ground: ground)
                    .frame(width: room.width, height: room.height)
                    .position(x: room.midX, y: room.midY)
            }
        }
        .ignoresSafeArea()
    }
}
