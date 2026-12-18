//
//  BrowserLayoutColumnShare.swift
//  CrestMac
//

import CoreGraphics

/// How the blocks down a side share its height, in the layout editor and in
/// the window alike. Each stands as tall as it is, and those that grow share
/// what is left. Where the side runs short, what grows gives way first, then
/// the tallest, each no shorter than its least, so nothing is pushed out of
/// the window while anything can still give. What is left is shared by the
/// growing blocks' weights.
struct BrowserLayoutColumnShare {
    // MARK: - Types

    /// One block down a side.
    struct Block: Equatable {
        /// How tall it stands while its side has room.
        let height: CGFloat
        /// The least it may shrink to where its side runs short.
        let least: CGFloat
        /// Whether it grows into what its side has left.
        let grows: Bool
        /// Its share of what is left beside the other blocks that grow.
        var weight: Int = 1
    }

    // MARK: - Variables

    /// How tall each block stands, in order.
    let heights: [CGFloat]
    /// What is left of the side that nothing grows into.
    let leftover: CGFloat

    // MARK: - Initializers

    /// How `blocks` share `room`.
    init(_ blocks: [Block], in room: CGFloat) {
        var heights = blocks.map(\.height)
        var over = heights.reduce(0, +) - room
        if over > 0.5 {
            let order = blocks.indices.sorted { lhs, rhs in
                blocks[lhs].grows != blocks[rhs].grows
                    ? blocks[lhs].grows : blocks[lhs].height > blocks[rhs].height
            }
            for index in order where over > 0 {
                let taken = min(over, max(0, heights[index] - blocks[index].least))
                heights[index] -= taken
                over -= taken
            }
        }
        let left = max(0, room - heights.reduce(0, +))
        let growing = blocks.indices.filter { blocks[$0].grows }
        let weights = CGFloat(growing.map { max(1, blocks[$0].weight) }.reduce(0, +))
        for index in growing { heights[index] += left * CGFloat(max(1, blocks[index].weight)) / weights }
        self.heights = heights
        leftover = growing.isEmpty ? left : 0
    }
}
