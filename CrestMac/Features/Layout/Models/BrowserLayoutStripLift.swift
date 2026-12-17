import CoreGraphics
import Foundation

/// A chip of the tab strip carried along it: where each chip stood when it
/// was lifted, how far the pointer has carried it, and so the order the
/// strip shows meanwhile and the list gap the chip lands in.
struct BrowserLayoutStripLift: Equatable {
    // MARK: - Types

    /// Where an entry of the strip starts along it, and how far it runs.
    struct Span: Equatable {
        let start: CGFloat
        let length: CGFloat

        var centre: CGFloat { start + length / 2 }
    }

    /// The list a lifted chip lands in and the row it lands before, or the
    /// list's end where `beforeRowID` is nil.
    struct Gap: Equatable {
        let placement: TabPlacement
        let beforeRowID: UUID?
    }

    // MARK: - Static Variables

    /// The line between the saved and the current tabs, as an entry of the
    /// strip's order.
    static let divider = UUID(uuidString: "C0A4E500-0000-4000-8000-0000000000D1")!

    // MARK: - Variables

    /// The lifted chip's row.
    let rowID: UUID
    /// The strip's entries as they stood when the chip was lifted, the
    /// divider among them.
    let entries: [UUID]
    /// Where each entry stood when the chip was lifted.
    let spans: [UUID: Span]
    /// The list each row stood in.
    let placements: [UUID: TabPlacement]
    /// The room the strip leaves between entries.
    let spacing: CGFloat
    /// How far the pointer has carried the chip along the strip.
    private(set) var travel: CGFloat = 0

    /// The entries in the order the strip shows them while the chip is
    /// carried: its leading edge passing an entry's middle puts it before
    /// that entry, and its trailing edge passing one puts it after, so a
    /// chip of any width reaches either end of the strip.
    var order: [UUID] {
        guard let span = spans[rowID] else { return entries }
        var rest = entries.filter { $0 != rowID }
        let middles = rest.map { spans[$0]?.centre ?? .infinity }
        let index =
            travel < 0
            ? middles.firstIndex { $0 > span.start + travel } ?? rest.count
            : (middles.lastIndex { $0 < span.start + span.length + travel }).map { $0 + 1 } ?? 0
        rest.insert(rowID, at: index)
        return rest
    }

    /// The gap the chip lands in, or nil where it lands where it stood.
    var gap: Gap? {
        let order = order
        guard order != entries, let index = order.firstIndex(of: rowID) else { return nil }
        let placement =
            order.firstIndex(of: Self.divider).map { index < $0 ? TabPlacement.saved : .current }
            ?? placements[rowID] ?? .current
        let next = order.dropFirst(index + 1).first
        return Gap(placement: placement, beforeRowID: next == Self.divider ? nil : next)
    }

    /// How far the chip stands from the place it lands in.
    var landingOffset: CGFloat {
        guard let span = spans[rowID], let start = starts(in: order)[rowID] else { return 0 }
        return span.start + travel - start
    }

    // MARK: - Initializers

    init(
        rowID: UUID, entries: [UUID], spans: [UUID: Span], placements: [UUID: TabPlacement], spacing: CGFloat
    ) {
        self.rowID = rowID
        self.entries = entries
        self.spans = spans
        self.placements = placements
        self.spacing = spacing
    }

    // MARK: - Actions - Carrying

    /// The lift with the chip carried `distance` along the strip, kept
    /// between the strip's ends, where it stays in sight.
    func carried(_ distance: CGFloat) -> Self {
        guard let span = spans[rowID] else { return self }
        let first = spans.values.map(\.start).min() ?? span.start
        let last = spans.values.map { $0.start + $0.length }.max() ?? span.start + span.length
        var carried = self
        carried.travel = min(max(distance, first - span.start), last - span.length - span.start)
        return carried
    }

    // MARK: - Actions - Reading

    /// How far each entry stands from where it stood when the chip was
    /// lifted: the carried chip by its travel, the rest by the room they make
    /// for it.
    func shifts() -> [UUID: CGFloat] {
        let starts = starts(in: order)
        var shifts: [UUID: CGFloat] = [:]
        for (id, span) in spans {
            shifts[id] = id == rowID ? travel : (starts[id] ?? span.start) - span.start
        }
        return shifts
    }

    /// Where each entry starts when the strip lays them out in `order`.
    private func starts(in order: [UUID]) -> [UUID: CGFloat] {
        var at = entries.compactMap { spans[$0]?.start }.min() ?? 0
        var starts: [UUID: CGFloat] = [:]
        for id in order {
            guard let span = spans[id] else { continue }
            starts[id] = at
            at += span.length + spacing
        }
        return starts
    }
}
