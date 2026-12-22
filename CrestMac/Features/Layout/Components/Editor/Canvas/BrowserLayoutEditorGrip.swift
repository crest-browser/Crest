//
//  BrowserLayoutEditorGrip.swift
//  CrestMac
//

import AppKit
import SwiftUI

/// A grabber on the selected piece in the layout editor: on the edge its run
/// ends at, which sizes it along its row or down its side; on its trailing
/// or leading edge down a wide side, which sizes the columns it takes there,
/// the other edge kept; or on the corner between its bottom and either, which
/// sizes both. Each stands on the line of the ring round the piece's plate,
/// and only where its edge can move.
struct BrowserLayoutEditorGrip: Hashable, Sendable {
    // MARK: - Types

    /// Which of a piece's bottom corners show a grabber, which the edges
    /// beside them keep clear of.
    struct Corners {
        var leading = false
        var trailing = false
    }

    // MARK: - Static Variables

    /// Sizes the piece along its run: across its row, or down its side.
    static let run = Self(sizesRun: true, sizesColumns: false)
    /// Sizes the columns the piece takes across a wide side from its
    /// trailing edge, and from its leading edge.
    static let columns = Self(sizesRun: false, sizesColumns: true)
    static let leadingColumns = Self(sizesRun: false, sizesColumns: true, isLeading: true)
    /// Sizes both from the corner between their edges, at the trailing
    /// edge's bottom and at the leading edge's.
    static let corner = Self(sizesRun: true, sizesColumns: true)
    static let leadingCorner = Self(sizesRun: true, sizesColumns: true, isLeading: true)
    /// Every grip, the corners first, so they take a press where they meet
    /// an edge's.
    static let all = [corner, leadingCorner, run, columns, leadingColumns]

    /// How far a corner's grabber runs along each edge past its curve.
    static let leg: CGFloat = 8
    /// The longest an edge's grabber runs, and the shortest it shows.
    static let length: CGFloat = 24
    static let least: CGFloat = 10
    /// How far either side of its line an edge's grabber takes a press, and
    /// how far a corner's reaches from its corner.
    static let reach: CGFloat = 6
    static let cornerReach: CGFloat = 12

    // MARK: - Variables

    /// Whether dragging it sizes the piece along its run.
    let sizesRun: Bool
    /// Whether dragging it sizes the columns the piece takes.
    let sizesColumns: Bool
    /// Whether it moves the piece's leading edge across a wide side rather
    /// than its trailing one.
    var isLeading = false

    /// Whether it stands on a corner, sizing both ways.
    var isCorner: Bool { sizesRun && sizesColumns }

    // MARK: - Actions - Reading

    /// Whether `placement`'s piece takes more than one size its way. A
    /// piece growing down a wide side takes its height from its share of
    /// what the side leaves, which the line between growers sets, so
    /// nothing sizes its run there.
    func isOffered(by placement: BrowserLayoutEditorFrames.Placement) -> Bool {
        let sharesRun = placement.piece.grows && placement.form == .column
        let columns = isLeading ? placement.leadingColumns : placement.columns
        return (!sizesRun || placement.sizesRun && !sharesRun) && (!sizesColumns || columns != nil)
    }

    /// Whether it moves the piece's trailing edge: across a row, its run's
    /// end; down a wide side, its columns'.
    func movesTrailing(_ placement: BrowserLayoutEditorFrames.Placement) -> Bool {
        !isLeading && (sizesColumns || placement.form.isAcross)
    }

    /// Whether it moves an edge across: the trailing one or the leading.
    func movesAcross(_ placement: BrowserLayoutEditorFrames.Placement) -> Bool {
        isLeading || movesTrailing(placement)
    }

    /// Whether it moves the piece's bottom edge: down a side, its run's end.
    func movesBottom(_ placement: BrowserLayoutEditorFrames.Placement) -> Bool {
        sizesRun && !placement.form.isAcross
    }

    /// The pointer over it: the frame-resize pointer for its edge or corner.
    func cursor(for placement: BrowserLayoutEditorFrames.Placement) -> NSCursor {
        let across = movesAcross(placement)
        let bottom = movesBottom(placement)
        let position: NSCursor.FrameResizePosition =
            switch (across, bottom, isLeading) {
            case (true, true, true): .bottomLeft
            case (true, true, false): .bottomRight
            case (true, false, true): .left
            case (true, false, false): .right
            default: .bottom
            }
        return NSCursor.frameResize(position: position, directions: .all)
    }

    // MARK: - Actions - Measuring

    /// The line it draws along `ring`, the line of the ring round the
    /// piece's plate, whose corners curve `radius`: along the straight run
    /// of its edge and half into each curve, up to its longest and clear of
    /// the corners' grabbers `beside` it; along a corner, its curve and a
    /// leg each way. Nil where an edge is too short to show it.
    func path(
        of placement: BrowserLayoutEditorFrames.Placement, around ring: CGRect, radius: CGFloat,
        beside: BrowserLayoutEditorGrip.Corners
    ) -> Path? {
        let across = movesAcross(placement)
        let bottom = movesBottom(placement)
        // The leading side's x, and which way is inward from it.
        let (x, inward): (CGFloat, CGFloat) = isLeading ? (ring.minX, 1) : (ring.maxX, -1)
        if across && bottom {
            let leg = min(Self.leg, max(0, ring.height - 2 * radius), max(0, ring.width - 2 * radius))
            var path = Path()
            path.move(to: CGPoint(x: x, y: ring.maxY - radius - leg))
            path.addLine(to: CGPoint(x: x, y: ring.maxY - radius))
            path.addArc(
                tangent1End: CGPoint(x: x, y: ring.maxY),
                tangent2End: CGPoint(x: x + inward * (radius + leg), y: ring.maxY), radius: radius)
            path.addLine(to: CGPoint(x: x + inward * (radius + leg), y: ring.maxY))
            return path
        }
        // Clear of the corners' grabbers where they show, half into the
        // curves otherwise.
        let shift = (radius + Self.leg) / 2
        let (edge, isBeside, center): (CGFloat, Bool, CGFloat) =
            across
            ? (
                ring.height, isLeading ? beside.leading : beside.trailing,
                ring.midY - ((isLeading ? beside.leading : beside.trailing) ? shift : 0)
            )
            : (
                ring.width, beside.leading || beside.trailing,
                ring.midX + (beside.leading ? shift : 0) - (beside.trailing ? shift : 0)
            )
        let room = isBeside ? edge - 2 * (radius + Self.leg + Self.reach) : edge - radius
        let length = min(Self.length, room)
        guard length >= Self.least else { return nil }
        var path = Path()
        if across {
            path.move(to: CGPoint(x: x, y: center - length / 2))
            path.addLine(to: CGPoint(x: x, y: center + length / 2))
        } else {
            path.move(to: CGPoint(x: center - length / 2, y: ring.maxY))
            path.addLine(to: CGPoint(x: center + length / 2, y: ring.maxY))
        }
        return path
    }

    /// Where it takes a press round `ring`: either side of its edge, along
    /// the edge's straight run, or round its corner.
    func hitRect(of placement: BrowserLayoutEditorFrames.Placement, around ring: CGRect, radius: CGFloat) -> CGRect {
        let across = movesAcross(placement)
        let bottom = movesBottom(placement)
        let x = isLeading ? ring.minX : ring.maxX
        if across && bottom {
            let reach = Self.cornerReach
            return CGRect(x: x - reach, y: ring.maxY - reach, width: 2 * reach, height: 2 * reach)
        }
        let reach = Self.reach
        return across
            ? CGRect(x: x - reach, y: ring.minY, width: 2 * reach, height: ring.height)
            : CGRect(x: ring.minX, y: ring.maxY - reach, width: ring.width, height: 2 * reach)
    }
}

extension BrowserLayoutEditorFrames.Placement {
    /// Whether the piece takes more than one size along its run where it
    /// stands, which its grabber there sets.
    var sizesRun: Bool {
        guard piece.kind.controlUnits == nil, let span else { return false }
        return span.maximum > span.minimum || span.grows
    }
}
