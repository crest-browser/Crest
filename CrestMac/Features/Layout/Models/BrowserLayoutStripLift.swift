import CoreGraphics
import Foundation

/// A chip of the tab strip carried along it: where each chip stood when it
/// was lifted, how far the pointer has carried it, and so the place the
/// strip makes for it meanwhile and the list gap it lands in. Across a bar
/// the pointer parts the chips, past a chip's outer quarter, so the chip is
/// held over the middle half of another, where it may make a split or a
/// folder with it.
///
/// A tab or a split goes into an open folder's band and out of it: the
/// band's chips part for it, and the band reaches over the room it makes.
/// While the pointer stays over a band's far end, the chip stays at the end
/// of that band; past it, the chip goes after the folder.
struct BrowserLayoutStripLift: Equatable {
    // MARK: - Types

    /// Where an entry of the strip starts along it, and how far it runs.
    struct Span: Equatable {
        let start: CGFloat
        let length: CGFloat

        var centre: CGFloat { start + length / 2 }
        var end: CGFloat { start + length }
    }

    /// The list a lifted chip lands in, the folder it goes into if any, and
    /// the row it lands before, or the end where `beforeRowID` is nil.
    struct Gap: Equatable {
        let placement: TabPlacement
        let folderID: UUID?
        let beforeRowID: UUID?
    }

    /// One item of the strip as the lift lays it out: a chip, or an open
    /// folder's band, which holds the folder's chip and then its `band`.
    struct Item: Equatable {
        let id: UUID
        /// What the folder's band holds after its chip, or nil for a chip.
        let band: [Item]?

        static func chip(_ id: UUID) -> Self { Self(id: id, band: nil) }
    }

    /// How far a band's surface reaches past its place at each end.
    struct Reach: Equatable {
        var leading: CGFloat = 0
        var trailing: CGFloat = 0
    }

    /// How far the strip's views stand from their places while a chip is
    /// carried or lands: its entries, the chips inside its bands, and its
    /// bands' surfaces.
    struct Motion: Equatable {
        /// The shift of each entry of the strip's own line.
        var entries: [UUID: CGFloat] = [:]
        /// The shift of each chip inside a band, a band's own chip among them.
        var chips: [UUID: CGFloat] = [:]
        var bands: [UUID: Reach] = [:]
        /// The carried chip.
        var carriedID: UUID?
        /// The carried chip and each folder that holds it, which draw over
        /// what they pass.
        var raised: Set<UUID> = []
    }

    /// Where the carried chip goes: into the band of `folderID`, nil for
    /// the strip's own line, before `beforeID`, nil at the end.
    private struct Place: Equatable {
        let folderID: UUID?
        let beforeID: UUID?
    }

    /// Where each chip and band starts when the strip lays out its items.
    private struct Layout: Equatable {
        var starts: [UUID: CGFloat] = [:]
        var bands: [UUID: Span] = [:]
    }

    // MARK: - Static Variables

    /// The line between the saved and the current tabs, as an entry of the
    /// strip's order.
    static let divider = UUID(uuidString: "C0A4E500-0000-4000-8000-0000000000D1")!

    // MARK: - Variables

    /// The lifted chip's row.
    let rowID: UUID
    /// The strip's items as they stood when the chip was lifted, the
    /// divider among them.
    let items: [Item]
    /// Where each chip stood when the chip was lifted, a band's chip by its
    /// own span.
    let spans: [UUID: Span]
    /// The list each entry of the strip's own line stood in.
    let placements: [UUID: TabPlacement]
    /// The room the strip leaves between entries, in its line and its bands.
    let spacing: CGFloat
    /// How far a band holds its chips in from its ends.
    let bandPadding: CGFloat
    /// How far the pointer has carried the chip along the strip.
    private(set) var travel: CGFloat = 0
    /// Where the pointer is along the strip, which parts the chips across a
    /// bar, or nil where the carried chip's own edges part them.
    private(set) var pointer: CGFloat?
    /// The place the strip keeps while a held chip's parts are open,
    /// however the pointer moves over them.
    private var heldPlace: Place?
    /// Every chip in the order the strip shows them, a band's chip before
    /// what the band holds.
    private let chips: [UUID]
    /// The folder whose band holds each chip there.
    private let folders: [UUID: UUID]
    /// The chips the carried one takes along: what a carried folder's band
    /// holds, which rides with it.
    private let riders: Set<UUID>
    /// Where the carried chip stood.
    private let origin: Place
    /// The strip laid out as it stood.
    private var resting = Layout()
    /// Where the strip's first entry starts, which every arrangement lays
    /// out from, the carried chip's place among them however it changes.
    private var lineStart: CGFloat = 0

    /// The place the strip makes for the chip while it is carried, as the
    /// sidebar does for its rows: across a bar, the pointer passing an
    /// entry's trailing quarter puts the chip after it, and passing back
    /// over its leading quarter puts it before; down a rail, the chip's
    /// leading edge passing an entry's middle puts it before that entry, and
    /// its trailing edge passing one puts it after.
    private var place: Place {
        if let heldPlace { return heldPlace }
        guard let span = spans[rowID], let lifted = chips.firstIndex(of: rowID) else { return origin }
        let rest = chips.filter { $0 != rowID && !riders.contains($0) }
        let index: Int
        if let pointer {
            // An entry stays before the chip until the pointer passes back
            // over its leading quarter, and comes before it once the pointer
            // passes its trailing quarter.
            index =
                chips.enumerated().filter { position, id in
                    guard id != rowID, !riders.contains(id), let other = spans[id] else { return false }
                    let share = position < lifted ? 0.25 : 0.75
                    return pointer > other.start + other.length * share
                }.count
        } else {
            let middles = rest.map { spans[$0]?.centre ?? .infinity }
            index =
                travel < 0
                ? middles.firstIndex { $0 > span.start + travel } ?? rest.count
                : (middles.lastIndex { $0 < span.end + travel }).map { $0 + 1 } ?? 0
        }
        return place(after: index > 0 ? rest[index - 1] : nil, before: index < rest.count ? rest[index] : nil)
    }

    /// The gap the chip lands in, or nil where it lands where it stood.
    var gap: Gap? {
        let place = place
        guard place != origin else { return nil }
        let beforeRowID = place.beforeID == Self.divider ? nil : place.beforeID
        if let folderID = place.folderID {
            return Gap(
                placement: placements[outermost(folderID)] ?? .current, folderID: folderID, beforeRowID: beforeRowID)
        }
        let line = arranged(at: place).map(\.id)
        let placement =
            line.firstIndex(of: Self.divider).map { divider in
                (line.firstIndex(of: rowID) ?? 0) < divider ? TabPlacement.saved : .current
            }
            ?? placements[outermost(rowID)] ?? .current
        return Gap(placement: placement, folderID: nil, beforeRowID: beforeRowID)
    }

    /// How far each view of the strip stands from its place while the chip
    /// is carried: the chip by its travel, the rest by the room they make
    /// for it, and each band reaching over the chips it holds then.
    var motion: Motion {
        let shown = layout(arranged(at: place))
        var motion = Motion(carriedID: rowID, raised: Set([rowID] + ancestors(of: rowID)))
        record(items, inBand: false, shown: shown, into: &motion)
        return motion
    }

    /// The motion that glides the chip from where it was let go into its
    /// place once the core has moved it there.
    var landing: Motion {
        let place = place
        let offset = travel - ((layout(arranged(at: place)).starts[rowID] ?? 0) - (resting.starts[rowID] ?? 0))
        var motion = Motion()
        // A folder with its band lands as the whole entry it is.
        if place.folderID == nil || Self.find(rowID, in: items)?.band != nil {
            motion.entries[rowID] = offset
        } else {
            motion.chips[rowID] = offset
        }
        return motion
    }

    // MARK: - Initializers

    init(
        rowID: UUID, items: [Item], spans: [UUID: Span], placements: [UUID: TabPlacement], spacing: CGFloat,
        bandPadding: CGFloat
    ) {
        self.rowID = rowID
        self.items = items
        self.spans = spans
        self.placements = placements
        self.spacing = spacing
        self.bandPadding = bandPadding
        var chips: [UUID] = []
        var folders: [UUID: UUID] = [:]
        Self.flatten(items, in: nil, chips: &chips, folders: &folders)
        self.chips = chips
        self.folders = folders
        riders = Set(
            chips.filter { id in
                var folderID = folders[id]
                while let next = folderID, next != rowID { folderID = folders[next] }
                return folderID == rowID
            })
        self.origin = Self.place(of: rowID, in: items, folderID: nil) ?? Place(folderID: nil, beforeID: nil)
        if let first = items.first, let span = spans[first.id] {
            lineStart = span.start - (first.band == nil ? 0 : bandPadding)
        }
        resting = layout(items)
    }

    // MARK: - Actions - Carrying

    /// The lift with the chip carried `distance` along the strip, kept
    /// between the strip's ends, where it stays in sight, and the pointer
    /// at `pointer` where it parts the chips.
    func carried(_ distance: CGFloat, pointer: CGFloat? = nil) -> Self {
        guard let span = spans[rowID] else { return self }
        let first = spans.values.map(\.start).min() ?? span.start
        let last = spans.values.map(\.end).max() ?? span.end
        var carried = self
        carried.travel = min(max(distance, first - span.start), last - span.length - span.start)
        carried.pointer = pointer
        return carried
    }

    /// The lift with the place it shows now kept, while `isHeld`, however
    /// far the chip is carried.
    func holding(_ isHeld: Bool) -> Self {
        var held = self
        held.heldPlace = isHeld ? heldPlace ?? place : nil
        return held
    }

    // MARK: - Actions - Reading

    /// Whether the place the strip makes for the chip differs from the one
    /// `other` made.
    func movesPlace(from other: Self?) -> Bool {
        other?.place != place
    }

    /// The chip other than the carried one whose middle half holds `x`,
    /// where the pointer leaves it in place, or nil where the pointer is
    /// between chips or over their ends.
    func entry(middleAt x: CGFloat) -> (id: UUID, span: Span)? {
        for id in chips where id != rowID && id != Self.divider && !riders.contains(id) {
            guard let span = spans[id] else { continue }
            if abs(x - span.centre) <= span.length / 4 { return (id, span) }
        }
        return nil
    }

    // MARK: - Actions - Placing

    /// The place between `previous` and `next` in the strip's order: in the
    /// band of whatever `next` stands in, unless a band ends after
    /// `previous` and the pointer is still over that band, which keeps the
    /// chip at its end.
    private func place(after previous: UUID?, before next: UUID?) -> Place {
        let outer = next.flatMap { folders[$0] }
        // The innermost band whose chips `previous` ends: its own, where it
        // is a band's chip.
        var band = previous.flatMap { id in resting.bands[id] != nil ? id : folders[id] }
        while let folderID = band, folderID != outer, !ancestors(of: outer).contains(folderID) {
            if let pointer, let reach = resting.bands[folderID], pointer <= reach.end {
                return Place(folderID: folderID, beforeID: nil)
            }
            band = folders[folderID]
        }
        return Place(folderID: outer, beforeID: next)
    }

    /// The strip's items with the carried chip moved to `place`.
    private func arranged(at place: Place) -> [Item] {
        guard let carried = Self.find(rowID, in: items) else { return items }
        return Self.inserting(carried, at: place, into: Self.removing(rowID, from: items), folderID: nil)
    }

    /// Each folder whose band holds `id`, innermost first.
    private func ancestors(of id: UUID?) -> [UUID] {
        var ancestors: [UUID] = []
        var folderID = id.flatMap { folders[$0] }
        while let next = folderID {
            ancestors.append(next)
            folderID = folders[next]
        }
        return ancestors
    }

    /// The entry of the strip's own line that holds `id`.
    private func outermost(_ id: UUID) -> UUID {
        ancestors(of: id).last ?? id
    }

    // MARK: - Actions - Laying Out

    /// Where each chip and band of `items` starts when the strip lays them
    /// out from where its first entry stood, which may be the carried chip.
    private func layout(_ items: [Item]) -> Layout {
        var layout = Layout()
        var x = lineStart
        lay(items, from: &x, into: &layout)
        return layout
    }

    private func lay(_ items: [Item], from x: inout CGFloat, into layout: inout Layout) {
        for (index, item) in items.enumerated() {
            if index > 0 { x += spacing }
            guard let band = item.band else {
                layout.starts[item.id] = x
                x += spans[item.id]?.length ?? 0
                continue
            }
            let start = x
            x += bandPadding
            layout.starts[item.id] = x
            x += spans[item.id]?.length ?? 0
            if !band.isEmpty {
                x += spacing
                lay(band, from: &x, into: &layout)
            }
            x += bandPadding
            layout.bands[item.id] = Span(start: start, length: x - start)
        }
    }

    /// Records into `motion` how far each view of `items`, as the strip
    /// draws them, stands from its place when the strip lays out as
    /// `shown`.
    private func record(_ items: [Item], inBand: Bool, shown: Layout, into motion: inout Motion) {
        for item in items {
            if item.id == rowID, item.band != nil {
                // A folder carried from a band rides whole, its band with it.
                motion.entries[item.id] = travel
                continue
            }
            let shift =
                item.id == rowID ? travel : (shown.starts[item.id] ?? 0) - (resting.starts[item.id] ?? 0)
            if let band = item.band {
                // A band's entry stays in place: its chip, what it holds and
                // its surface move instead.
                if !inBand { motion.entries[item.id] = 0 }
                motion.chips[item.id] = shift
                if let from = resting.bands[item.id], let to = shown.bands[item.id] {
                    motion.bands[item.id] = Reach(leading: from.start - to.start, trailing: to.end - from.end)
                }
                record(band, inBand: true, shown: shown, into: &motion)
            } else if inBand {
                motion.chips[item.id] = shift
            } else {
                motion.entries[item.id] = shift
            }
        }
    }

    // MARK: - Actions - Items

    private static func flatten(
        _ items: [Item], in folderID: UUID?, chips: inout [UUID], folders: inout [UUID: UUID]
    ) {
        for item in items {
            chips.append(item.id)
            if let folderID { folders[item.id] = folderID }
            if let band = item.band { flatten(band, in: item.id, chips: &chips, folders: &folders) }
        }
    }

    /// Where `id` stands in `items`: the band holding it and what follows it.
    private static func place(of id: UUID, in items: [Item], folderID: UUID?) -> Place? {
        for (index, item) in items.enumerated() {
            if item.id == id {
                return Place(folderID: folderID, beforeID: index + 1 < items.count ? items[index + 1].id : nil)
            }
            if let band = item.band, let place = place(of: id, in: band, folderID: item.id) { return place }
        }
        return nil
    }

    private static func find(_ id: UUID, in items: [Item]) -> Item? {
        for item in items {
            if item.id == id { return item }
            if let band = item.band, let found = find(id, in: band) { return found }
        }
        return nil
    }

    private static func removing(_ id: UUID, from items: [Item]) -> [Item] {
        items.filter { $0.id != id }.map { item in
            item.band.map { Item(id: item.id, band: removing(id, from: $0)) } ?? item
        }
    }

    /// `items` with `carried` put at `place`, where `items` is what the band
    /// of `folderID` holds, nil for the strip's own line.
    private static func inserting(_ carried: Item, at place: Place, into items: [Item], folderID: UUID?) -> [Item] {
        if place.folderID == folderID {
            var items = items
            let index = place.beforeID.flatMap { id in items.firstIndex { $0.id == id } } ?? items.count
            items.insert(carried, at: index)
            return items
        }
        return items.map { item in
            item.band.map { Item(id: item.id, band: inserting(carried, at: place, into: $0, folderID: item.id)) }
                ?? item
        }
    }
}
