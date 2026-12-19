//
//  BrowserLayoutRowFit.swift
//  CrestMac
//

import SwiftUI

/// Lays a row of pieces side by side the way a stack does, and folds pieces
/// away when the row is too narrow for them all. Room that holds nothing
/// gives way first, so a row whose columns are all taken keeps its pieces on
/// them. Then pieces fold: the lowest fold priority
/// first, later pieces before earlier ones, then, when the row is still too
/// narrow, the pieces whose priority is zero, those the More menu does
/// first. A piece the row keeps in view, as the window's buttons and the
/// Site Controls, never folds. Once a piece the menu does folds, the row's
/// overflow button takes its place at the end. A piece sized in grid units
/// that may draw narrower, as the address field may, gives up room before
/// anything folds. The sides are kept wide enough for what never folds.
struct BrowserLayoutRowFit: Layout {
    // MARK: - Types

    /// The fold priority a piece carries into the row; zero never folds.
    struct FoldPriority: LayoutValueKey {
        static let defaultValue = 0
    }

    /// Marks the row's overflow button, which shows only once a piece folds.
    struct IsOverflow: LayoutValueKey {
        static let defaultValue = false
    }

    /// Marks a piece the row keeps in view however narrow it is.
    struct KeepsInView: LayoutValueKey {
        static let defaultValue = false
    }

    /// Marks a piece the overflow button's menu does once it folds.
    struct FoldsIntoMenu: LayoutValueKey {
        static let defaultValue = false
    }

    /// Marks room that holds nothing, which gives way, with the spacing
    /// beside it, before anything folds, so a row whose columns are all
    /// taken keeps its pieces on them.
    struct IsSpace: LayoutValueKey {
        static let defaultValue = false
    }

    struct Cache {
        /// The narrowest each piece draws.
        var widths: [CGFloat] = []
        /// The width each piece takes while the row has room: its least
        /// width, or a compressible piece's full width.
        var full: [CGFloat] = []
        var grows: [Bool] = []
    }

    // MARK: - Static Variables

    /// How far past the row's end a folded piece sits, so the piece can tell
    /// it folded from where it is drawn.
    static let foldedOffset: CGFloat = 100_000

    /// Wider than any window: a piece this wide given all the room there is
    /// grows into the row's room, and a narrower one stops at its full size.
    private static let unbounded: CGFloat = 50_000

    // MARK: - Variables

    let spacing: CGFloat
    /// Whether pieces fold; the editor keeps every piece in place to edit.
    let folds: Bool

    // MARK: - Initializers

    func makeCache(subviews: Subviews) -> Cache {
        var cache = Cache()
        for subview in subviews {
            let least = subview.sizeThatFits(ProposedViewSize(width: 0, height: nil)).width
            let most = subview.sizeThatFits(ProposedViewSize(width: .infinity, height: nil)).width
            let grows = most >= Self.unbounded
            cache.widths.append(least)
            cache.full.append(grows ? least : max(least, most))
            cache.grows.append(grows)
        }
        return cache
    }

    func updateCache(_ cache: inout Cache, subviews: Subviews) {
        cache = makeCache(subviews: subviews)
    }

    // MARK: - Actions - Layout

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        let height =
            subviews.map { $0.sizeThatFits(ProposedViewSize(width: nil, height: proposal.height)).height }
            .max() ?? 0
        let width = proposal.width ?? needed(shown: pieces(of: subviews, cache: cache), cache: cache)
        return CGSize(width: width, height: proposal.height ?? height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        let shown = shown(in: bounds.width, subviews: subviews, cache: cache)
        let fixed = shown.filter { !cache.grows[$0] }.reduce(0) { $0 + cache.full[$1] }
        let growers = shown.filter { cache.grows[$0] }
        let gaps = CGFloat(max(0, shown.count - 1)) * spacing
        let least = growers.reduce(0) { $0 + cache.widths[$1] }
        let spare = max(0, bounds.width - fixed - gaps - least)
        let share = growers.isEmpty ? 0 : spare / CGFloat(growers.count)
        // Compressible pieces give up their room in proportion to what they
        // may give, once nothing else can.
        let short = max(0, fixed + gaps + least - bounds.width)
        let slack = shown.reduce(0) { $0 + cache.full[$1] - cache.widths[$1] }
        let giving = slack > 0 ? min(1, short / slack) : 0

        var x = bounds.minX
        for index in subviews.indices {
            guard shown.contains(index) else {
                // A piece with nothing to show stands where it is, taking no
                // room; a folded one sits past the row's end, where the row
                // clips it.
                let isEmpty = !subviews[index][IsOverflow.self] && !cache.grows[index] && cache.full[index] == 0
                subviews[index].place(
                    at: CGPoint(x: isEmpty ? x : bounds.minX + Self.foldedOffset, y: bounds.minY), proposal: .zero)
                continue
            }
            let full = cache.full[index]
            let width =
                cache.grows[index] ? cache.widths[index] + share : full - (full - cache.widths[index]) * giving
            subviews[index].place(
                at: CGPoint(x: x, y: bounds.midY), anchor: .leading,
                proposal: ProposedViewSize(width: width, height: bounds.height))
            x += width + spacing
        }
    }

    // MARK: - Actions - Folding

    /// The pieces that stay in a row this wide. A piece folds only when the
    /// row is too narrow even with every piece that may draw narrower at its
    /// least width.
    private func shown(in width: CGFloat, subviews: Subviews, cache: Cache) -> [Int] {
        var shown = pieces(of: subviews, cache: cache)
        // Room that holds nothing goes first, the last first.
        for index in shown.reversed() where subviews[index][IsSpace.self] {
            guard leastNeeded(shown: shown, cache: cache) > width + 0.5 else { break }
            shown.removeAll { $0 == index }
        }
        guard folds, leastNeeded(shown: shown, cache: cache) > width + 0.5 else { return shown }
        let overflow = subviews.indices.filter { subviews[$0][IsOverflow.self] }
        for index in foldOrder(of: subviews, cache: cache) where leastNeeded(shown: shown, cache: cache) > width + 0.5 {
            shown.removeAll { $0 == index }
            if subviews[index][FoldsIntoMenu.self], !overflow.allSatisfy(shown.contains) { shown += overflow }
        }
        return shown
    }

    /// The order pieces fold in: by priority, the lowest first, then those
    /// whose priority is zero, those the menu does first; later pieces
    /// before earlier ones. A piece the row keeps in view never folds.
    private func foldOrder(of subviews: Subviews, cache: Cache) -> [Int] {
        func rank(_ index: Int) -> Int {
            let priority = subviews[index][FoldPriority.self]
            if priority > 0 { return priority }
            return subviews[index][FoldsIntoMenu.self] ? Int.max - 1 : Int.max
        }
        return pieces(of: subviews, cache: cache)
            .filter { !subviews[$0][KeepsInView.self] }
            .sorted { (rank($0), -$0) < (rank($1), -$1) }
    }

    /// Every subview but the overflow button and a piece with nothing to
    /// show, such as pinned extensions while a Space has none, which takes
    /// no room and no spacing.
    private func pieces(of subviews: Subviews, cache: Cache) -> [Int] {
        subviews.indices.filter { !subviews[$0][IsOverflow.self] && (cache.full[$0] > 0 || cache.grows[$0]) }
    }

    private func needed(shown: [Int], cache: Cache) -> CGFloat {
        shown.reduce(0) { $0 + cache.full[$1] } + CGFloat(max(0, shown.count - 1)) * spacing
    }

    private func leastNeeded(shown: [Int], cache: Cache) -> CGFloat {
        shown.reduce(0) { $0 + cache.widths[$1] } + CGFloat(max(0, shown.count - 1)) * spacing
    }
}
