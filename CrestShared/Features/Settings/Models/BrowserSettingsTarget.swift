import SwiftUI

/// A section of a Settings page, and optionally one row in it, that the page
/// scrolls to and points out when it next shows them.
struct BrowserSettingsTarget: Hashable, Sendable {
    // MARK: - Types

    /// The scroll identity of one drawing of a section, which tells apart
    /// the drawing of a section a page also draws among its hidden ones.
    struct Anchor: Hashable, Sendable {
        let section: SettingsSection
        let isHidden: Bool
    }

    // MARK: - Static Variables

    /// How long the target row stays pointed out after the page scrolls to it.
    static let highlightHold: Duration = .seconds(1.5)

    // MARK: - Variables

    let section: SettingsSection
    let item: SettingsItem?
}

/// Scrolls a page to its section, or to the row in it, when a target names
/// that section, then briefly points out the row and lets the target go.
struct BrowserSettingsTargetScroll: ViewModifier {
    // MARK: - Variables

    let section: SettingsSection
    let rows: [SettingsItem]
    /// Whether this drawing of the section answers `target`, where a page
    /// draws one section more than once.
    let claims: (BrowserSettingsTarget) -> Bool
    /// Whether this drawing is among the page's hidden sections.
    let isHidden: Bool

    @State private var highlightedItem: SettingsItem?
    @Environment(\.browserSettingsTarget) private var environmentTarget
    @Environment(\.browserSettingsScrollProxy) private var pageProxy
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    #if os(macOS)
        @Environment(\.browserSettingsTabState) private var tabState
    #endif

    // MARK: - Actions - Drawing

    func body(content: Content) -> some View {
        ScrollViewReader { sectionProxy in
            let proxy = pageProxy ?? sectionProxy
            content
                .environment(\.browserSettingsHighlightedItem, highlightedItem)
                .task(id: target) {
                    guard let target, claims(target) else { return }
                    await Task.yield()
                    guard !Task.isCancelled, self.target == target else { return }
                    let item = target.item.flatMap { rows.contains($0) ? $0 : nil }
                    if let item {
                        proxy.scrollTo(item, anchor: .center)
                        withAnimation(appearing) { highlightedItem = item }
                    } else {
                        proxy.scrollTo(anchor, anchor: .top)
                    }
                    clearTarget()
                }
                .task(id: highlightedItem) {
                    guard highlightedItem != nil else { return }
                    try? await Task.sleep(for: BrowserSettingsTarget.highlightHold)
                    guard !Task.isCancelled else { return }
                    withAnimation(fading) { highlightedItem = nil }
                }
        }
        .id(anchor)
    }

    private var anchor: BrowserSettingsTarget.Anchor {
        BrowserSettingsTarget.Anchor(section: section, isHidden: isHidden)
    }

    private var appearing: Animation? {
        .easeOut(duration: CrestMotion.feedbackPresentationTransition).unlessReducingMotion(reduceMotion)
    }

    private var fading: Animation? {
        .easeOut(duration: CrestMotion.dismissalTransition).unlessReducingMotion(reduceMotion)
    }

    // MARK: - Actions - Target

    private var target: BrowserSettingsTarget? {
        #if os(macOS)
            if let tabState { return tabState.requestedTarget }
        #endif
        return environmentTarget?.wrappedValue
    }

    private func clearTarget() {
        #if os(macOS)
            if let tabState {
                tabState.requestedTarget = nil
                return
            }
        #endif
        environmentTarget?.wrappedValue = nil
    }
}

/// Gives a page's sections the scroll view they sit in, and brings the
/// target's section on screen. A form draws only the rows in view, and can
/// scroll only to a section it hasn't drawn, so a section further down
/// draws, and scrolls to and points out its row itself, only once this has
/// brought it there.
struct BrowserSettingsTargetPage: ViewModifier {
    // MARK: - Types

    /// Sections a page draws only once they're shown, which a target among
    /// them shows before the page scrolls to it.
    struct Hidden {
        let isShown: Bool
        let holds: (BrowserSettingsTarget) -> Bool
        let show: () -> Void
    }

    private struct Pending: Hashable {
        let target: BrowserSettingsTarget
        let showsHidden: Bool?
    }

    // MARK: - Variables

    let hidden: Hidden?

    /// The target the page scrolled to that no section has claimed yet.
    @State private var unclaimed: BrowserSettingsTarget?
    @Environment(\.browserSettingsTarget) private var environmentTarget
    #if os(macOS)
        @Environment(\.browserSettingsTabState) private var tabState
    #endif

    // MARK: - Actions - Drawing

    func body(content: Content) -> some View {
        ScrollViewReader { proxy in
            content
                .environment(\.browserSettingsScrollProxy, proxy)
                .task(id: pending) {
                    guard let target else { return }
                    let isHidden = hidden?.holds(target) ?? false
                    // Showing the hidden sections changes `pending`, which
                    // runs this again once they're drawn.
                    if let hidden, !hidden.isShown, isHidden { return hidden.show() }
                    // A section already drawn scrolls to the target and
                    // claims it first, so the page scrolls only to one it
                    // hasn't drawn, and never undoes a section's scroll.
                    try? await Task.sleep(for: Self.claimWait)
                    guard !Task.isCancelled, self.target == target else { return }
                    let anchor = BrowserSettingsTarget.Anchor(section: target.section, isHidden: isHidden)
                    proxy.scrollTo(anchor, anchor: .top)
                    // A section this brought on screen claims the target as
                    // it draws; one the page doesn't draw never does, so the
                    // page lets it go rather than leave it for another page,
                    // and lets it go too if the page goes first.
                    unclaimed = target
                    try? await Task.sleep(for: BrowserSettingsTarget.highlightHold)
                    guard !Task.isCancelled, self.target == target else { return }
                    unclaimed = nil
                    clearTarget()
                }
                .onDisappear {
                    if let unclaimed, target == unclaimed { clearTarget() }
                    unclaimed = nil
                }
        }
    }

    /// How long the page waits for a section already drawn to claim a target.
    private static let claimWait: Duration = .milliseconds(100)

    private var pending: Pending? {
        target.map { Pending(target: $0, showsHidden: hidden?.isShown) }
    }

    // MARK: - Actions - Target

    private var target: BrowserSettingsTarget? {
        #if os(macOS)
            if let tabState { return tabState.requestedTarget }
        #endif
        return environmentTarget?.wrappedValue
    }

    private func clearTarget() {
        #if os(macOS)
            if let tabState {
                tabState.requestedTarget = nil
                return
            }
        #endif
        environmentTarget?.wrappedValue = nil
    }
}

extension View {
    /// Lets the Settings page this form draws scroll to a target, wherever
    /// in the form its section sits, showing its `hidden` sections first
    /// when the target is among them.
    func browserSettingsTargetPage(hidden: BrowserSettingsTargetPage.Hidden? = nil) -> some View {
        modifier(BrowserSettingsTargetPage(hidden: hidden))
    }

    /// Lets a target that names `section` scroll this drawing of it into view
    /// and point out one of its `rows`. Where a page draws the section more
    /// than once, `claims` picks the drawing that answers a target, and
    /// `isHidden` marks the one among the page's hidden sections.
    func browserSettingsTargetScroll(
        _ section: SettingsSection,
        rows: [SettingsItem],
        claims: ((BrowserSettingsTarget) -> Bool)? = nil,
        isHidden: Bool = false
    ) -> some View {
        modifier(
            BrowserSettingsTargetScroll(
                section: section, rows: rows, claims: claims ?? { $0.section == section }, isHidden: isHidden))
    }
}

private struct BrowserSettingsTargetKey: EnvironmentKey {
    static let defaultValue: Binding<BrowserSettingsTarget?>? = nil
}

private struct BrowserSettingsHighlightedItemKey: EnvironmentKey {
    static let defaultValue: SettingsItem? = nil
}

private struct BrowserSettingsScrollProxyKey: EnvironmentKey {
    static var defaultValue: ScrollViewProxy? { nil }
}

extension EnvironmentValues {
    /// The target a Settings page scrolls to on arrival, and clears once it
    /// has, where no Mac Settings tab holds one.
    var browserSettingsTarget: Binding<BrowserSettingsTarget?>? {
        get { self[BrowserSettingsTargetKey.self] }
        set { self[BrowserSettingsTargetKey.self] = newValue }
    }

    /// The row a Settings page is pointing out, for a moment after scrolling
    /// to it.
    var browserSettingsHighlightedItem: SettingsItem? {
        get { self[BrowserSettingsHighlightedItemKey.self] }
        set { self[BrowserSettingsHighlightedItemKey.self] = newValue }
    }

    /// The scroll view a Settings page's form scrolls in, which a section
    /// drawn inside the form can't reach from where it sits.
    var browserSettingsScrollProxy: ScrollViewProxy? {
        get { self[BrowserSettingsScrollProxyKey.self] }
        set { self[BrowserSettingsScrollProxyKey.self] = newValue }
    }
}
