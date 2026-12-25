import CoreGraphics

/// The columns the Library's rows keep, which its running heads share so the
/// two line up. On the Mac they are the address field's: a row's icon stands
/// in the column the field keeps for its glyph, where the sidebar's tabs start
/// their icons, with the field's gap before the title.
enum BrowserUtilityListMetrics {
    #if os(macOS)
        /// How far a row's contents, and a running head, stand in from the
        /// row's edges.
        static let contentInset = BrowserSidebarTabRowMetrics.pointer.contentLeadingInset
        /// The gap between a row's icon and its title.
        static let iconSpacing = BrowserSidebarAddressFieldMetrics.pointer.contentSpacing
    #else
        static let contentInset = CrestSpacing.extraSmall
        static let iconSpacing: CGFloat = 10
    #endif

    /// The square a row's icon or picture is drawn in.
    static let iconSize: CGFloat = 24
}
