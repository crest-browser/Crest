import Foundation

/// How two pieces that grow beside each other split the room they share:
/// the first's part of it, from a quarter to three quarters, as the weights
/// the core keeps for each.
struct BrowserLayoutShare: Hashable, Sendable {
    // MARK: - Static Variables

    static let quarter = Self(first: 1, second: 3, title: "¼")
    static let third = Self(first: 1, second: 2, title: "⅓")
    static let half = Self(first: 1, second: 1, title: "½")
    static let twoThirds = Self(first: 2, second: 1, title: "⅔")
    static let threeQuarters = Self(first: 3, second: 1, title: "¾")

    /// Every share, the first's part growing.
    static let all = [quarter, third, half, twoThirds, threeQuarters]

    // MARK: - Variables

    /// The weights the first piece and the second take.
    let first: Int
    let second: Int
    /// The first's part, as a fraction.
    let title: String

    /// The first's part of the room.
    var fraction: Double { Double(first) / Double(first + second) }

    /// The same split read from the second piece.
    var other: Self { Self.of(second, second: first) ?? .half }

    // MARK: - Actions - Reading

    /// The share whose weights are `first` and `second`, or nil where they
    /// make none of these.
    static func of(_ first: Int, second: Int) -> Self? {
        all.first { $0.first == first && $0.second == second }
    }

    /// The share nearest to the first piece taking `fraction` of the room.
    static func nearest(_ fraction: Double) -> Self {
        all.min { abs($0.fraction - fraction) < abs($1.fraction - fraction) } ?? .half
    }
}
