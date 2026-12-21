//
//  BrowserLayoutEditorGrip.swift
//  CrestMac
//

import AppKit
import SwiftUI

/// A grabber on the selected piece in the layout editor: on the edge its run
/// ends at, which sizes it along its row or down its side; on its trailing
/// edge down a wide side, which sizes the columns it takes there; or on the
/// corner between the two, which sizes both. Each stands on the line of the
/// ring round the piece's plate, and only where its edge can move.
struct BrowserLayoutEditorGrip: Hashable, Sendable {
    // MARK: - Static Variables

    /// Sizes the piece along its run: across its row, or down its side.
    static let run = Self(sizesRun: true, sizesColumns: false)
    /// Sizes the columns the piece takes across a wide side.
    static let columns = Self(sizesRun: false, sizesColumns: true)
    /// Sizes both from the corner between their edges.
    static let corner = Self(sizesRun: true, sizesColumns: true)
    /// Every grip, the corner first, so it takes a press where it meets an
    /// edge's.
    static let all = [corner, run, columns]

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

    // MARK: - Actions - Reading

    /// Whether `placement`'s piece takes more than one size its way. A
    /// piece growing down a wide side takes its height from its share of
    /// what the side leaves, which the line between growers sets, so
    /// nothing sizes its run there.
    func isOffered(by placement: BrowserLayoutEditorFrames.Placement) -> Bool {
        let sharesRun = placement.piece.grows && placement.form == .column
        return (!sizesRun || placement.sizesRun && !sharesRun) && (!sizesColumns || placement.columns != nil)
    }

    /// Whether it moves the piece's trailing edge: across a row, its run's
    /// end; down a wide side, its columns'.
    func movesTrailing(_ placement: BrowserLayoutEditorFrames.Placement) -> Bool {
        sizesColumns || placement.form.isAcross
    }

    /// Whether it moves the piece's bottom edge: down a side, its run's end.
    func movesBottom(_ placement: BrowserLayoutEditorFrames.Placement) -> Bool {
        sizesRun && !placement.form.isAcross
    }

    /// The pointer over it: the frame-resize pointer for its edge or corner.
    func cursor(for placement: BrowserLayoutEditorFrames.Placement) -> NSCursor {
        let trailing = movesTrailing(placement)
        let bottom = movesBottom(placement)
        let position: NSCursor.FrameResizePosition =
            trailing && bottom ? .bottomRight : trailing ? .right : .bottom
        return NSCursor.frameResize(position: position, directions: .all)
    }

    // MARK: - Actions - Measuring

    /// The line it draws along `ring`, the line of the ring round the
    /// piece's plate, whose corners curve `radius`: along the straight run
    /// of its edge and half into each curve, up to its longest and clear of
    /// a corner's grabber where `beside` has one; along a corner, its curve
    /// and a leg each way. Nil where an edge is too short to show it.
    func path(
        of placement: BrowserLayoutEditorFrames.Placement, around ring: CGRect, radius: CGFloat, beside: Bool
    ) -> Path? {
        let trailing = movesTrailing(placement)
        let bottom = movesBottom(placement)
        if trailing && bottom {
            let leg = min(Self.leg, max(0, ring.height - 2 * radius), max(0, ring.width - 2 * radius))
            var path = Path()
            path.move(to: CGPoint(x: ring.maxX, y: ring.maxY - radius - leg))
            path.addLine(to: CGPoint(x: ring.maxX, y: ring.maxY - radius))
            path.addArc(
                tangent1End: CGPoint(x: ring.maxX, y: ring.maxY),
                tangent2End: CGPoint(x: ring.maxX - radius - leg, y: ring.maxY), radius: radius)
            path.addLine(to: CGPoint(x: ring.maxX - radius - leg, y: ring.maxY))
            return path
        }
        // Clear of the corner's grabber where it shows, half into the
        // curves otherwise.
        let edge = trailing ? ring.height : ring.width
        let room = beside ? edge - 2 * (radius + Self.leg + Self.reach) : edge - radius
        let length = min(Self.length, room)
        guard length >= Self.least else { return nil }
        var path = Path()
        if trailing {
            let center = beside ? ring.midY - (radius + Self.leg) / 2 : ring.midY
            path.move(to: CGPoint(x: ring.maxX, y: center - length / 2))
            path.addLine(to: CGPoint(x: ring.maxX, y: center + length / 2))
        } else {
            let center = beside ? ring.midX - (radius + Self.leg) / 2 : ring.midX
            path.move(to: CGPoint(x: center - length / 2, y: ring.maxY))
            path.addLine(to: CGPoint(x: center + length / 2, y: ring.maxY))
        }
        return path
    }

    /// Where it takes a press round `ring`: either side of its edge, along
    /// the edge's straight run, or round its corner.
    func hitRect(of placement: BrowserLayoutEditorFrames.Placement, around ring: CGRect, radius: CGFloat) -> CGRect {
        let trailing = movesTrailing(placement)
        let bottom = movesBottom(placement)
        if trailing && bottom {
            let reach = Self.cornerReach
            return CGRect(x: ring.maxX - reach, y: ring.maxY - reach, width: 2 * reach, height: 2 * reach)
        }
        let reach = Self.reach
        return trailing
            ? CGRect(x: ring.maxX - reach, y: ring.minY, width: 2 * reach, height: ring.height)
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
