import Foundation

/// A part of a settings page that stays folded away until the person opens
/// it, such as Appearance's More Customization.
///
/// A page draws one only through a ``BrowserSettingsDisclosureRegion``, and a
/// row that lives inside one names it, so a search that finds the row opens
/// the region and scrolls to the row's section inside it.
struct BrowserSettingsDisclosure: Hashable, Sendable {
    // MARK: - Static Variables

    /// The fine tuning at the end of Appearance.
    static let moreCustomization = BrowserSettingsDisclosure(name: "moreCustomization")

    // MARK: - Variables

    /// The region's identity, which the anchors of the sections inside it
    /// derive from.
    let name: String
}
