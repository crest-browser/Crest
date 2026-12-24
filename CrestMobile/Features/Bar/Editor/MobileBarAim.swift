import SwiftUI

/// Where a carried piece goes if it is let go now.
///
/// It keeps every frame as it was when the piece was picked up, so a bar that
/// parts under the finger never changes the aim. Everything is measured from
/// the side the language starts at.
struct MobileBarAim {
    // MARK: - Types

    /// A piece that stays where it is, and where that was.
    private struct Resting {
        let piece: BarPiece
        let frame: CGRect
    }

    // MARK: - Static Variables

    /// How much of the address at either side belongs to the row, not to the
    /// address's ends, and how much of it does for a button that already
    /// stands at one, which rests close to that side.
    private static let addressEdge: CGFloat = 28
    private static let heldAddressEdge: CGFloat = 14
    /// How far outside the bar a piece still goes into it, and how far one
    /// that is over the bar goes before it leaves.
    private static let reach: CGFloat = 12
    private static let hold: CGFloat = 24

    // MARK: - Variables

    private let spot: MobileBarSpot
    private let start: CGRect
    private let stage: MobileBarStage
    private let edge: BarEdge
    private let row: [Resting]
    private let column: [Resting]
    /// All of the row as it was, and the column's strip where there is one.
    private let bar: CGRect
    private let columnStrip: CGRect?
    private let addressEdge: CGFloat
    private var isOverBar: Bool
    /// What letting go where the piece was picked up asks for, which changes
    /// nothing. A piece that has no neighbour on screen to pass, or that the
    /// bar is too narrow to show, is back in its place there too.
    private var home: BarEdit?
    /// The change letting go makes, or nil where it makes none.
    private(set) var edit: BarEdit?

    private var piece: BarPiece { spot.piece }

    // MARK: - Initializers

    /// The aim of what was picked up at `spot`, on a screen that shows
    /// `fitted`, with its pieces where `frames` has them.
    init(
        _ spot: MobileBarSpot, at start: CGRect, in fitted: BarFitted, frames: MobileBarFrames, hasColumn: Bool,
        on stage: MobileBarStage
    ) {
        func resting(_ pieces: [BarPiece], in place: MobileBarSpot.Place) -> [Resting] {
            pieces.compactMap { piece in
                guard piece != spot.piece, let frame = frames[MobileBarSpot(place, piece)] else { return nil }
                return Resting(piece: piece, frame: stage.fromStart(frame))
            }
        }
        self.spot = spot
        self.start = stage.fromStart(start)
        self.stage = stage
        edge = fitted.edge
        row = resting(fitted.before + [.address] + fitted.after, in: .bar)
        let strip = hasColumn ? stage.fromStart(stage.columnStrip) : nil
        columnStrip = strip
        // A toolbar of the system's may not say where its buttons are.
        column = resting(fitted.column, in: .column).filter { strip?.intersects($0.frame) == true }
        addressEdge = fitted.lead == spot.piece || fitted.trail == spot.piece ? Self.heldAddressEdge : Self.addressEdge
        isOverBar = spot.place == .bar
        bar = row.reduce(isOverBar ? self.start : .null) { $0.union($1.frame) }
        home = aimed(self.start)
    }

    // MARK: - Actions - Aiming

    /// Follows the piece `travel` from where it was picked up. True when
    /// letting go would now make another change.
    mutating func move(by travel: CGSize) -> Bool {
        let width = stage.layoutDirection == .rightToLeft ? -travel.width : travel.width
        let carried = start.offsetBy(dx: width, dy: travel.height)
        let aimed = aimed(carried)
        let next = aimed == home ? nil : aimed
        guard next != edit else { return false }
        edit = next
        return true
    }

    /// What the piece asks for while it lies at `carried`.
    private mutating func aimed(_ carried: CGRect) -> BarEdit? {
        piece == .address ? addressEdit(carried) : buttonEdit(CGPoint(x: carried.midX, y: carried.midY))
    }

    /// The address keeps to the row, and takes the bar along past the middle
    /// of the screen. It is wide, so the side it moves toward passes a piece.
    private func addressEdit(_ carried: CGRect) -> BarEdit {
        let far: BarEdge = carried.midY < stage.frame.midY ? .top : .bottom
        guard far == edge else { return .moveBar(MoveBar(edge: far)) }
        let next = row.first { resting in
            let side = resting.frame.midX < start.midX ? carried.minX : carried.maxX
            return side < resting.frame.midX
        }
        return .putInRow(PutInRow(piece: piece, before: next?.piece))
    }

    private mutating func buttonEdit(_ point: CGPoint) -> BarEdit? {
        let room = isOverBar ? Self.hold : Self.reach
        isOverBar = bar.insetBy(dx: -room, dy: -room).contains(point)
        if let address = row.first(where: { $0.piece == .address })?.frame.insetBy(dx: addressEdge, dy: 0),
            address.contains(point)
        {
            return .putInAddress(PutInAddress(piece: piece, end: point.x < address.midX ? .lead : .trail))
        }
        if isOverBar {
            let next = row.first { point.x < boundary(of: $0, in: .bar) }
            return .putInRow(PutInRow(piece: piece, before: next?.piece))
        }
        if columnStrip?.contains(point) == true {
            let next = column.first { point.y < boundary(of: $0, in: .column) }
            return .putInColumn(PutInColumn(piece: piece, before: next?.piece))
        }
        return spot.place == .tray ? nil : .takeOutOfBar(TakeOutOfBar(piece: piece))
    }

    /// Where the button passes `resting` in the run at `place`.
    private func boundary(of resting: Resting, in place: MobileBarSpot.Place) -> CGFloat {
        let lifted = spot.place == place ? MobileAimSpan(start, isAcross: place == .bar) : nil
        return MobileAimSpan(resting.frame, isAcross: place == .bar).boundary(for: lifted)
    }
}

extension MobileBarStage {
    /// `rect` measured from the side the language starts at.
    fileprivate func fromStart(_ rect: CGRect) -> CGRect {
        guard layoutDirection == .rightToLeft else { return rect }
        return CGRect(x: frame.minX + frame.maxX - rect.maxX, y: rect.minY, width: rect.width, height: rect.height)
    }
}
