import SwiftUI

/// The geometry and type Site Controls take in the shell that shows them: a
/// compact popover under the pointer, or a sheet a finger works.
struct SiteControlsMetrics {
    // MARK: - Static Variables

    /// The popover on the Mac, and on an iPad wide enough for one.
    static let popover = SiteControlsMetrics(
        width: 352, padding: CrestSpacing.large, sectionSpacing: CrestSpacing.large,
        labelSpacing: CrestSpacing.small, faviconSize: 36, actionTileHeight: 44, actionGlyphSize: 18,
        tileSpacing: CrestSpacing.small + 2, extensionTileHeight: 44, waitingHeight: 52, toggleHeight: 48,
        toggleSymbolSize: 28, stacksToggleTiles: false, wideToggleHeight: 48, toggleColumns: 2, rowHeight: 34,
        rowInset: 3, glyphSize: 15, chipHeight: 26, glassIconSize: 30, glassIconGlyphSize: 12, sectionHeight: 20,
        cardRadius: CrestRadius.control, cardInset: CrestSpacing.extraSmall,
        keepsRootHeight: true,
        titleFont: CrestTypography.display(16, relativeTo: .headline), detailFont: CrestTypography.note,
        rowFont: .system(size: 13), valueFont: .system(size: 12), tileFont: .system(size: 11, weight: .medium),
        textButtonFont: CrestTypography.label, pageTitleFont: CrestTypography.display(16, relativeTo: .headline))

    /// The sheet on iPhone, and on an iPad too narrow for a popover.
    static let sheet = SiteControlsMetrics(
        width: nil, padding: CrestSpacing.large, sectionSpacing: CrestSpacing.extraLarge,
        labelSpacing: CrestSpacing.small, faviconSize: 44, actionTileHeight: 56, actionGlyphSize: 22,
        tileSpacing: CrestSpacing.medium, extensionTileHeight: 56, waitingHeight: 60, toggleHeight: 96,
        toggleSymbolSize: 32, stacksToggleTiles: true, wideToggleHeight: 60, toggleColumns: 3, rowHeight: 50,
        rowInset: 4, glyphSize: 19, chipHeight: 30, glassIconSize: 44, glassIconGlyphSize: 17, sectionHeight: 24,
        cardRadius: CrestRadius.card, cardInset: CrestSpacing.small,
        keepsRootHeight: false,
        titleFont: CrestTypography.display(20, relativeTo: .title3), detailFont: .footnote, rowFont: .body,
        valueFont: .callout, tileFont: .caption.weight(.medium), textButtonFont: .body.weight(.semibold),
        pageTitleFont: CrestTypography.display(18, relativeTo: .headline))

    // MARK: - Variables

    /// The popover's width, or nil for a sheet's, which takes the screen's.
    let width: CGFloat?
    let padding: CGFloat
    /// The room between a page's title and its rows.
    let sectionSpacing: CGFloat
    /// The room between a page's caps label and the rows it labels.
    let labelSpacing: CGFloat
    let faviconSize: CGFloat
    let actionTileHeight: CGFloat
    let actionGlyphSize: CGFloat
    /// The gap between any two of the root's cards and tiles, across and
    /// down alike, so every card sits the same distance from the next.
    let tileSpacing: CGFloat
    let extensionTileHeight: CGFloat
    let waitingHeight: CGFloat
    let toggleHeight: CGFloat
    /// The circle a toggle tile's symbol sits in.
    let toggleSymbolSize: CGFloat
    /// Whether a toggle tile stands its symbol over its title, as a
    /// finger's tiles do, rather than beside it.
    let stacksToggleTiles: Bool
    /// A toggle tile as wide as Site Controls, such as Ads and Trackers,
    /// which always stands its symbol beside its title.
    let wideToggleHeight: CGFloat
    let toggleColumns: Int
    /// A row's height, its hover surface's too.
    let rowHeight: CGFloat
    /// The room inside a row above and below its content.
    let rowInset: CGFloat
    let glyphSize: CGFloat
    let chipHeight: CGFloat
    /// A round glass button at a page's corner, such as Back or Done, and
    /// its symbol.
    let glassIconSize: CGFloat
    let glassIconGlyphSize: CGFloat
    /// A caps label's line, which its text button may stand a little taller
    /// than.
    let sectionHeight: CGFloat
    /// The corners of every card, tile and group of rows, alike.
    let cardRadius: CGFloat
    /// How far a group's rows stand in from its card, so their hover
    /// surfaces sit inside it with even corners.
    let cardInset: CGFloat
    /// Whether a page keeps the root's height, so a popover never resizes.
    let keepsRootHeight: Bool
    /// Who the page is, in Crest's display face.
    let titleFont: Font
    let detailFont: Font
    let rowFont: Font
    let valueFont: Font
    let tileFont: Font
    /// A text button beside a caps label, such as Edit or Manage.
    let textButtonFont: Font
    /// A page's title over its rows, in Crest's display face.
    let pageTitleFont: Font

    /// The corners of a row's hover surface inside a card, which follow the
    /// card's own.
    var rowRadius: CGFloat { cardRadius - cardInset }

    /// How far a card's content stands in from its edges: as far as a row's
    /// text stands in from a group's card, so text lines up across cards and
    /// with the caps labels over them.
    var cardPadding: CGFloat { cardInset + CrestFormRowButtonStyle.reach }
}

extension EnvironmentValues {
    /// The metrics of the shell showing Site Controls.
    @Entry var siteControlsMetrics = SiteControlsMetrics.popover
    /// The tallest a popover of Site Controls may be where it opens; a root
    /// with more scrolls.
    @Entry var siteControlsMaxHeight = CGFloat.infinity
}
