import SwiftUI

/// The drawn geometry of the sidebar's navigation strip, resolved once per
/// shell rather than spelled out by each fork of the strip.
///
/// The strip holds the same three controls everywhere — back, forward, and
/// reload — and what changes between shells is only how big they are, how far
/// apart, and how far the row is held off the sidebar's edges.
struct BrowserSidebarNavigationControlMetrics: Equatable, Sendable {
    // MARK: - Types

    /// The narrower strip a pointer shell draws where its full one does not
    /// fit beside the window's own controls.
    struct Narrowing: Equatable, Sendable {
        /// The hit target's width for back, forward and reload.
        let controlWidth: CGFloat
        /// The narrowest those targets squeeze to, with the trailing
        /// accessory's, before the strip gives up reload.
        let minimumControlWidth: CGFloat
        /// The developer reload menu's width beside reload.
        let reloadMenuWidth: CGFloat
        /// How far the window's own controls, and the gap kept beside them,
        /// reach into the strip.
        let windowControlsClearance: CGFloat
        let trailingInset: CGFloat
    }

    // MARK: - Variables

    /// The gap between adjacent controls.
    let controlSpacing: CGFloat

    /// The gap the leading spacer will not compress below, which is what keeps
    /// the strip clear of whatever sits to its left.
    let leadingSpacerMinimum: CGFloat

    /// The hit target each control claims.
    let controlSize: CGSize

    /// The narrow chevron beside the reload control that opens the developer
    /// reload menu. It is deliberately narrower than a full target: it sits
    /// flush against reload and the two read as one control.
    let reloadMenuControlSize: CGSize

    /// The back and forward chevrons' own font.
    let historySymbolFont: Font

    /// The reload glyph's point size, which the reload control turns into its
    /// own font so the spin animation stays centered.
    let reloadSymbolPointSize: CGFloat

    let leadingInset: CGFloat

    let trailingInset: CGFloat

    /// The band the strip occupies, read together with `growsWithContent`.
    let barHeight: CGFloat

    /// Whether `barHeight` is a floor the strip may grow past.
    ///
    /// A pointer shell pins the strip: it stands in for the window's titlebar
    /// and has to line up with the system's own controls beside it. A touch
    /// shell has nothing to line up with and lets an accessibility text size
    /// push the row taller.
    let growsWithContent: Bool

    /// The breathing room added above and below once the reader has chosen an
    /// accessibility text size.
    let accessibilityVerticalPadding: CGFloat

    /// How far the window's own controls, and the gap kept beside them,
    /// reach into the strip from its leading edge, or nil where nothing
    /// shares the strip.
    let windowControlsClearance: CGFloat?

    /// Where a leading accessory, such as the sidebar toggle, starts beside
    /// the window's own controls, or nil where nothing shares the strip.
    let leadingAccessoryClearance: CGFloat?

    /// The narrower controls the strip takes where these do not fit beside
    /// the window's own, or nil for a strip that never narrows.
    let narrowing: Narrowing?

    /// A pointer shell: compact targets in a titlebar-height strip, held off
    /// the sidebar's trailing edge.
    static let pointer = BrowserSidebarNavigationControlMetrics(
        controlSpacing: 1,
        leadingSpacerMinimum: CrestSpacing.small,
        controlSize: CGSize(
            width: BrowserChromeLayout.sidebarNavigationControlHitTarget,
            height: BrowserChromeLayout.sidebarNavigationControlHitTarget
        ),
        reloadMenuControlSize: CGSize(
            width: 18,
            height: BrowserChromeLayout.sidebarNavigationControlHitTarget
        ),
        historySymbolFont: .system(
            size: BrowserChromeLayout.sidebarNavigationSymbolPointSize,
            weight: .regular
        ),
        reloadSymbolPointSize: BrowserChromeLayout
            .sidebarNavigationSymbolPointSize,
        leadingInset: 0,
        trailingInset: BrowserChromeLayout.sidebarNavigationTrailingInset,
        barHeight: BrowserChromeLayout.sidebarTitlebarHeight,
        growsWithContent: false,
        accessibilityVerticalPadding: 0,
        // The window's zoom button ends 80 pt in; the strip keeps 12 pt
        // clear of it, or 6 pt once it narrows. A leading accessory stands
        // just beside it, its glyph as far from the zoom button as the
        // window's buttons are from each other. At the sidebar's narrowest,
        // back, forward, reload and a trailing accessory share what is left
        // at the narrowest width a target takes.
        windowControlsClearance: 92,
        leadingAccessoryClearance: 84,
        narrowing: Narrowing(
            controlWidth: 24, minimumControlWidth: 18, reloadMenuWidth: 14, windowControlsClearance: 86,
            trailingInset: 6)
    )

    /// A page bar, a Quick Window's toolbar or a page card's: the pointer
    /// shell's controls drawn narrower and side by side, since back and
    /// forward sit beside the address field rather than spread along a strip
    /// of their own.
    static let pageBar = BrowserSidebarNavigationControlMetrics(
        controlSpacing: 0,
        leadingSpacerMinimum: 0,
        controlSize: CGSize(width: 24, height: BrowserChromeLayout.sidebarNavigationControlHitTarget),
        reloadMenuControlSize: pointer.reloadMenuControlSize,
        historySymbolFont: pointer.historySymbolFont,
        reloadSymbolPointSize: pointer.reloadSymbolPointSize,
        leadingInset: 0,
        trailingInset: 0,
        barHeight: pointer.barHeight,
        growsWithContent: false,
        accessibilityVerticalPadding: 0,
        windowControlsClearance: nil,
        leadingAccessoryClearance: nil,
        narrowing: nil
    )

    /// A touch shell: touch targets, a symmetric gutter, and a strip that
    /// grows with the reader's text.
    static let touch = BrowserSidebarNavigationControlMetrics(
        controlSpacing: 2,
        leadingSpacerMinimum: 0,
        controlSize: CGSize(width: CrestLayout.touchHitTarget, height: CrestLayout.touchHitTarget),
        reloadMenuControlSize: CGSize(width: 28, height: CrestLayout.touchHitTarget),
        historySymbolFont: .system(size: 17, weight: .medium),
        reloadSymbolPointSize: BrowserChromeSymbolLabel.defaultPointSize,
        leadingInset: 14,
        trailingInset: 14,
        barHeight: 48,
        growsWithContent: true,
        accessibilityVerticalPadding: 8,
        windowControlsClearance: nil,
        leadingAccessoryClearance: nil,
        narrowing: nil
    )

    // MARK: - Actions - Fitting

    /// The strip that fits `width`: back and forward always, at these sizes
    /// where reload and, on a local page, the developer reload menu fit
    /// beside them, or else narrower. A leading accessory folds away first,
    /// so it never takes room from navigation; the developer menu folds away
    /// before reload does, then the controls squeeze toward the narrowest a
    /// target takes, and reload goes only where even that cannot hold it;
    /// ⌘R still reloads. A trailing accessory stays at every width.
    /// `besideWindowControls` is false where the window's own controls sit
    /// elsewhere, as they do with the sidebar on the right.
    func fitting(
        width: CGFloat, includesDeveloperMenu: Bool, besideWindowControls: Bool,
        accessories: BrowserSidebarNavigationStripAccessories = .none
    ) -> BrowserSidebarNavigationStripFit {
        let clearance = besideWindowControls ? windowControlsClearance : nil
        guard let narrowing else {
            return BrowserSidebarNavigationStripFit(
                metrics: self, showsReload: true, showsDeveloperMenu: includesDeveloperMenu,
                showsLeadingAccessory: accessories.leading)
        }
        if accessories.leading,
            required(clearance, developerMenu: includesDeveloperMenu, accessories: accessories) <= width
        {
            return BrowserSidebarNavigationStripFit(
                metrics: self, showsReload: true, showsDeveloperMenu: includesDeveloperMenu,
                showsLeadingAccessory: true)
        }
        let trailingOnly = BrowserSidebarNavigationStripAccessories(leading: false, trailing: accessories.trailing)
        if required(clearance, developerMenu: includesDeveloperMenu, accessories: trailingOnly) <= width {
            return BrowserSidebarNavigationStripFit(
                metrics: self, showsReload: true, showsDeveloperMenu: includesDeveloperMenu,
                showsLeadingAccessory: false)
        }
        // Narrower controls keep everything the strip shows a while longer,
        // so widening the sidebar only ever adds or enlarges a control.
        let narrow = narrowed(narrowing, controlWidth: narrowing.controlWidth)
        let narrowClearance = besideWindowControls ? narrow.windowControlsClearance : nil
        if narrow.required(narrowClearance, developerMenu: includesDeveloperMenu, accessories: trailingOnly) <= width {
            return BrowserSidebarNavigationStripFit(
                metrics: narrow, showsReload: true, showsDeveloperMenu: includesDeveloperMenu,
                showsLeadingAccessory: false)
        }
        // Then the targets share what is left evenly, never wider than the
        // narrow strip's nor narrower than a target takes.
        let room = width - (narrowClearance ?? leadingInset) - narrowing.trailingInset
        let others = accessories.trailing ? 3 : 2
        let showsReload = room / CGFloat(others + 1) >= narrowing.minimumControlWidth
        let share = room / CGFloat(showsReload ? others + 1 : others)
        let controlWidth = min(max(share, narrowing.minimumControlWidth), narrowing.controlWidth)
        return BrowserSidebarNavigationStripFit(
            metrics: narrowed(narrowing, controlWidth: controlWidth), showsReload: showsReload,
            showsDeveloperMenu: false, showsLeadingAccessory: false)
    }

    /// Where a leading accessory starts: just beside the window's own
    /// controls, or held off the strip's edge as far as its trailing end is.
    func leadingAccessoryStart(besideWindowControls: Bool) -> CGFloat {
        (besideWindowControls ? leadingAccessoryClearance : nil) ?? trailingInset
    }

    /// The width the strip needs beside `clearance` for back, forward and
    /// reload, the developer menu where asked for, and `accessories`.
    private func required(
        _ clearance: CGFloat?, developerMenu: Bool, accessories: BrowserSidebarNavigationStripAccessories
    ) -> CGFloat {
        let menu = developerMenu ? reloadMenuControlSize.width : 0
        let trailing = accessories.trailing ? controlSize.width + controlSpacing : 0
        let lead: CGFloat
        if accessories.leading {
            lead =
                leadingAccessoryStart(besideWindowControls: clearance != nil) + controlSize.width
                + leadingSpacerMinimum
        } else {
            lead = clearance ?? leadingInset + leadingSpacerMinimum
        }
        return lead + controlSize.width * 3 + controlSpacing * 2 + menu + trailing + trailingInset
    }

    /// These metrics with `narrowing`'s insets and targets `controlWidth`
    /// wide.
    private func narrowed(_ narrowing: Narrowing, controlWidth: CGFloat) -> BrowserSidebarNavigationControlMetrics {
        BrowserSidebarNavigationControlMetrics(
            controlSpacing: 0,
            leadingSpacerMinimum: 0,
            controlSize: CGSize(width: controlWidth, height: controlSize.height),
            reloadMenuControlSize: CGSize(width: narrowing.reloadMenuWidth, height: reloadMenuControlSize.height),
            historySymbolFont: historySymbolFont,
            reloadSymbolPointSize: reloadSymbolPointSize,
            leadingInset: leadingInset,
            trailingInset: narrowing.trailingInset,
            barHeight: barHeight,
            growsWithContent: growsWithContent,
            accessibilityVerticalPadding: accessibilityVerticalPadding,
            windowControlsClearance: narrowing.windowControlsClearance,
            leadingAccessoryClearance: nil,
            narrowing: nil)
    }
}

/// The navigation strip as a width lets it be drawn: its metrics, and which
/// of the controls besides back and forward it keeps.
struct BrowserSidebarNavigationStripFit: Equatable, Sendable {
    let metrics: BrowserSidebarNavigationControlMetrics
    let showsReload: Bool
    let showsDeveloperMenu: Bool
    let showsLeadingAccessory: Bool
}

/// The shell's own controls the strip holds either side of navigation,
/// which it makes room for as it fits.
struct BrowserSidebarNavigationStripAccessories: Equatable, Sendable {
    /// No accessory the strip makes room for.
    static let none = BrowserSidebarNavigationStripAccessories(leading: false, trailing: false)

    /// A control beside the window's own, such as the sidebar toggle, which
    /// the strip gives up before narrowing anything else.
    let leading: Bool
    /// A control after reload, which stays at every width.
    let trailing: Bool
}
