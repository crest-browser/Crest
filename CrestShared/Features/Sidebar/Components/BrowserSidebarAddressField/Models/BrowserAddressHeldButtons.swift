import SwiftUI

/// The buttons an address field holds at its two ends, in order, as its
/// layout places them. One that keeps its room stands at the field's edge;
/// one that shows on hover floats just inside those over the address while
/// the pointer is over the field, as a tab's close button floats over its
/// title, so nothing moves as it comes and goes. The field's owner draws
/// each one.
@MainActor
struct BrowserAddressHeldButtons {
    // MARK: - Types

    /// One button the field holds, where it stands.
    struct Button: Identifiable {
        /// The layout's button this one draws.
        let held: LayoutHeldButton
        /// Whether it floats over the address on hover rather than keeping
        /// its room at the edge.
        let showsOnHover: Bool

        var id: UUID { held.id }
    }

    // MARK: - Static Variables

    /// A field that holds no buttons of the layout's.
    static var none: Self { Self(leading: [], trailing: []) }

    // MARK: - Variables

    /// The buttons at the field's start, before its lock, from the edge in.
    var leading: [Button]
    /// The buttons at the field's end, after its address, from the address
    /// out.
    var trailing: [Button]

    /// The buttons at the start that keep their room.
    var leadingKept: [Button] { leading.filter { !$0.showsOnHover } }
    /// The buttons at the end that keep their room.
    var trailingKept: [Button] { trailing.filter { !$0.showsOnHover } }
    /// The buttons at the start that float over the address on hover.
    var leadingFloating: [Button] { leading.filter(\.showsOnHover) }
    /// The buttons at the end that float over the address on hover.
    var trailingFloating: [Button] { trailing.filter(\.showsOnHover) }

    /// Whether any button floats over the address on hover.
    var floats: Bool { !leadingFloating.isEmpty || !trailingFloating.isEmpty }

    // MARK: - Actions - Measuring

    /// Where each button that keeps its room stands in a field drawn in
    /// `rect` with `metrics`: those at its start from its leading edge in,
    /// those at its end out to its trailing edge, each a square down the
    /// field's middle.
    func keptFrames(in rect: CGRect, metrics: BrowserSidebarAddressFieldMetrics) -> [UUID: CGRect] {
        let size = BrowserSidebarAddressFieldMetrics.securityControlSize
        let trailingStart =
            rect.maxX - metrics.horizontalPadding - Self.width(of: trailingKept, spacing: metrics.accessorySpacing)
        var frames: [UUID: CGRect] = [:]
        for (buttons, start) in [(leadingKept, rect.minX + metrics.horizontalPadding), (trailingKept, trailingStart)] {
            for (index, button) in buttons.enumerated() {
                let x = start + CGFloat(index) * (size + metrics.accessorySpacing)
                frames[button.id] = CGRect(x: x, y: rect.midY - size / 2, width: size, height: size)
            }
        }
        return frames
    }

    /// How wide `buttons` stand side by side, `spacing` apart.
    static func width(of buttons: [Button], spacing: CGFloat) -> CGFloat {
        guard !buttons.isEmpty else { return 0 }
        let size = BrowserSidebarAddressFieldMetrics.securityControlSize
        return CGFloat(buttons.count) * size + CGFloat(buttons.count - 1) * spacing
    }
}
