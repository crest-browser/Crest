import SwiftUI
import UIKit

/// Brings into view the heading of the section a settings form has just
/// scrolled to.
///
/// SwiftUI scrolls a form only to a row. A section's heading isn't one, so a
/// search result's section lands with its first row at the top and its
/// heading under the navigation bar. The form's collection view knows where
/// each heading is, so this asks it directly. Where the form can't be found
/// it does nothing, and the section stays where SwiftUI put it.
@MainActor
final class BrowserSettingsFormHeadingReveal {
    // MARK: - Static Variables

    /// How far from the top a row may sit and still count as the one a
    /// scroll just brought there.
    private static let rowTolerance: CGFloat = 2

    // MARK: - Variables

    /// An empty view behind the form, from which the form's own collection
    /// view is found.
    fileprivate weak var marker: UIView?

    // MARK: - Actions - Scrolling

    /// Scrolls so the heading of the section whose row sits at the top of
    /// the form lands just below what covers the form's top. A section the
    /// end of the page keeps lower down has no row at the top, and its
    /// heading is in view already, so the form stays where it is.
    /// It moves at once where `reduceMotion` asks for less motion.
    func revealHeadingAtTop(reduceMotion: Bool) {
        guard let list = formList else { return }
        let inset = list.adjustedContentInset
        let top = list.contentOffset.y + inset.top
        guard
            let topRow = list.indexPathsForVisibleItems
                .compactMap({ list.layoutAttributesForItem(at: $0) })
                .min(by: { abs($0.frame.minY - top) < abs($1.frame.minY - top) }),
            abs(topRow.frame.minY - top) <= Self.rowTolerance,
            let heading = list.layoutAttributesForSupplementaryElement(
                ofKind: UICollectionView.elementKindSectionHeader,
                at: IndexPath(item: 0, section: topRow.indexPath.section))
        else { return }
        let lowest = -inset.top
        let highest = max(lowest, list.contentSize.height + inset.bottom - list.bounds.height)
        let offset = min(max(heading.frame.minY - inset.top, lowest), highest)
        guard abs(offset - list.contentOffset.y) > 0.5 else { return }
        let move = { list.contentOffset = CGPoint(x: list.contentOffset.x, y: offset) }
        if reduceMotion {
            move()
        } else {
            UIView.animate(withDuration: CrestMotion.scrollAlignmentTransition, animations: move)
        }
    }

    // MARK: - Actions - Finding the form

    /// The collection view nearest the marker: the form it sits behind.
    private var formList: UICollectionView? {
        var ancestor = marker?.superview
        while let view = ancestor {
            if let list = Self.firstList(in: view) { return list }
            ancestor = view.superview
        }
        return nil
    }

    private static func firstList(in root: UIView) -> UICollectionView? {
        var queue = [root]
        while !queue.isEmpty {
            let view = queue.removeFirst()
            if let list = view as? UICollectionView { return list }
            queue.append(contentsOf: view.subviews)
        }
        return nil
    }
}

extension View {
    /// Lets `reveal` find the collection view of the form this is applied to.
    func browserSettingsFormHeadingReveal(_ reveal: BrowserSettingsFormHeadingReveal) -> some View {
        background(BrowserSettingsFormHeadingRevealMarker(reveal: reveal))
    }
}

private struct BrowserSettingsFormHeadingRevealMarker: UIViewRepresentable {
    let reveal: BrowserSettingsFormHeadingReveal

    func makeUIView(context: Context) -> UIView {
        let marker = UIView()
        marker.isUserInteractionEnabled = false
        reveal.marker = marker
        return marker
    }

    func updateUIView(_ marker: UIView, context: Context) {
        reveal.marker = marker
    }
}
