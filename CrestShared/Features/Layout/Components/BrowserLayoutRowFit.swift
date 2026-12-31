import SwiftUI

/// Lays a row of pieces side by side where the core places them. The row
/// measures how narrow each piece may draw, how wide it stands while the row
/// has room and whether it grows, and the core answers where each stands:
/// what gives way where the row runs short, what folds into the row's More
/// menu, and how the rest share the room. A piece with nothing to show takes
/// no room, and a folded one sits past the row's end, where the row clips
/// it.
struct BrowserLayoutRowFit: Layout {
    // MARK: - Types

    /// The piece a subview draws, which the core places.
    struct PieceID: LayoutValueKey {
        static let defaultValue: UUID? = nil
    }

    /// The width down to which a subview shows its piece whole, before it
    /// shows a button for it; zero for one that narrows freely.
    struct WholeWidth: LayoutValueKey {
        static let defaultValue: CGFloat = 0
    }

    /// Marks the row's overflow button, which shows only once a piece folds.
    struct IsOverflow: LayoutValueKey {
        static let defaultValue = false
    }

    /// One update for the entire row, including pieces that fold without a
    /// menu item. No child has to observe its own position.
    struct Overflow: Equatable, Sendable {
        var folded: Set<UUID> = []
        var pieces: [LayoutPiece] = []
    }

    struct Cache {
        var measures: [LayoutMeasure] = []
        var full: [CGFloat] = []
        var naturalWidth: CGFloat = 0
        var menuIndex: Int?
        var question: PlaceRow?
        var placement: LayoutRowPlacement?
        var spots: [UUID: LayoutRowSpot] = [:]
        var overflow: Overflow?
    }

    // MARK: - Static Variables

    private static let foldedOffset: CGFloat = 100_000

    /// Wider than any window: a piece this wide given all the room there is
    /// grows into the row's room, and a narrower one stops at its full size.
    private static let unbounded: CGFloat = 50_000

    // MARK: - Variables

    let row: LayoutRow
    let spacing: CGFloat
    /// Whether pieces fold; the editor keeps every piece in place to edit.
    let folds: Bool
    /// The pieces that never fold, as the core names them.
    let keptInView: [UUID]
    let core: CrestCore
    var hiddenButtons: [UUID] = []
    var onOverflow: (@MainActor @Sendable (Overflow) -> Void)?

    // MARK: - Initializers

    func makeCache(subviews: Subviews) -> Cache {
        var cache = Cache()
        for subview in subviews {
            let least = subview.sizeThatFits(ProposedViewSize(width: 0, height: nil)).width
            let most = subview.sizeThatFits(ProposedViewSize(width: .infinity, height: nil)).width
            let grows = most >= Self.unbounded
            let full = grows ? least : max(least, most)
            if let id = subview[PieceID.self] {
                cache.naturalWidth += full
                cache.measures.append(
                    LayoutMeasure(
                        componentID: id, least: least, full: full, grows: grows, whole: subview[WholeWidth.self]))
            } else if subview[IsOverflow.self] {
                cache.menuIndex = cache.full.count
            }
            cache.full.append(full)
        }
        return cache
    }

    func updateCache(_ cache: inout Cache, subviews: Subviews) {
        let measured = makeCache(subviews: subviews)
        cache.measures = measured.measures
        cache.full = measured.full
        cache.naturalWidth = measured.naturalWidth
        cache.menuIndex = measured.menuIndex
    }

    // MARK: - Actions - Layout

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        let width = proposal.width ?? (cache.naturalWidth + CGFloat(max(0, cache.measures.count - 1)) * spacing)
        let height = proposal.height ?? subviews.reduce(0) { max($0, $1.sizeThatFits(.unspecified).height) }
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        let question = PlaceRow(
            row: row, width: bounds.width, gap: spacing, folds: folds,
            moreWidth: cache.menuIndex.map { cache.full[$0] } ?? 0, keptInView: keptInView, measures: cache.measures,
            keepsInReach: false, hiddenButtons: hiddenButtons)
        // Placement is a pure function of these inputs. Reuse only an exact
        // answer, even within a range where the same pieces stay folded.
        if cache.question != question {
            let placement = try? core.query(question)
            cache.placement = placement
            cache.question = placement == nil ? nil : question
            cache.spots.removeAll(keepingCapacity: true)
            var overflow = Overflow(pieces: placement?.more ?? [])
            for spot in placement?.spots ?? [] {
                cache.spots[spot.componentID] = spot
                if spot.isFolded { overflow.folded.insert(spot.componentID) }
            }
            if let onOverflow, overflow != cache.overflow {
                cache.overflow = overflow
                // Publish together after SwiftUI's current layout pass.
                DispatchQueue.main.async { [overflow] in onOverflow(overflow) }
            }
        }
        var fallback = bounds.minX
        for index in subviews.indices {
            if index == cache.menuIndex {
                place(subviews[index], at: cache.placement?.moreX, width: cache.full[index], in: bounds)
            } else if let id = subviews[index][PieceID.self], let spot = cache.spots[id] {
                place(subviews[index], at: spot.isFolded ? nil : spot.x, width: spot.width, in: bounds)
            } else {
                // Without the core's answer, every piece stands at its full
                // width, one after another.
                place(subviews[index], at: fallback - bounds.minX, width: cache.full[index], in: bounds)
                fallback += cache.full[index] + spacing
            }
        }
    }

    /// Stands `subview` `width` wide `x` from the row's start, or past the
    /// row's end, where the row clips it, where it has no place.
    private func place(_ subview: LayoutSubview, at x: Double?, width: CGFloat, in bounds: CGRect) {
        guard let x else {
            subview.place(at: CGPoint(x: bounds.minX + Self.foldedOffset, y: bounds.minY), proposal: .zero)
            return
        }
        subview.place(
            at: CGPoint(x: bounds.minX + x, y: bounds.midY), anchor: .leading,
            proposal: ProposedViewSize(width: width, height: bounds.height))
    }
}
