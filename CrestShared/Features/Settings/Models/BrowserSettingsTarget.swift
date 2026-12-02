import SwiftUI

/// A section of a Settings page, and optionally one row in it, that the page
/// scrolls to and points out when it next shows them.
struct BrowserSettingsTarget: Hashable, Sendable {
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
    /// Shows the target's section where it's drawn hidden, leaving the
    /// target for that section once it appears, instead of scrolling here.
    let reveal: (() -> Void)?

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
                .id(section)
                .environment(\.browserSettingsHighlightedItem, highlightedItem)
                .task(id: target) {
                    guard let target, claims(target) else { return }
                    if let reveal { return reveal() }
                    await Task.yield()
                    guard !Task.isCancelled, self.target == target else { return }
                    let item = target.item.flatMap { rows.contains($0) ? $0 : nil }
                    if let item {
                        proxy.scrollTo(item, anchor: .center)
                        withAnimation(appearing) { highlightedItem = item }
                    } else {
                        proxy.scrollTo(section, anchor: .top)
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
/// target's section or row on screen. A form draws only the rows in view, so
/// a section further down draws, and scrolls to and points out its row
/// itself, only once this has brought it there.
struct BrowserSettingsTargetPage: ViewModifier {
    // MARK: - Variables

    @Environment(\.browserSettingsTarget) private var environmentTarget
    #if os(macOS)
        @Environment(\.browserSettingsTabState) private var tabState
    #endif

    // MARK: - Actions - Drawing

    func body(content: Content) -> some View {
        ScrollViewReader { proxy in
            content
                .environment(\.browserSettingsScrollProxy, proxy)
                .task(id: target) {
                    guard let target else { return }
                    await Task.yield()
                    guard !Task.isCancelled, self.target == target else { return }
                    proxy.scrollTo(target.section, anchor: .top)
                    if let item = target.item { proxy.scrollTo(item, anchor: .center) }
                }
        }
    }

    // MARK: - Actions - Target

    private var target: BrowserSettingsTarget? {
        #if os(macOS)
            if let tabState { return tabState.requestedTarget }
        #endif
        return environmentTarget?.wrappedValue
    }
}

extension View {
    /// Lets the Settings page this form draws scroll to a target, wherever
    /// in the form its section sits.
    func browserSettingsTargetPage() -> some View {
        modifier(BrowserSettingsTargetPage())
    }

    /// Lets a target that names `section` scroll this drawing of it into view
    /// and point out one of its `rows`. Where a page draws the section more
    /// than once, `claims` picks the drawing that answers a target.
    func browserSettingsTargetScroll(
        _ section: SettingsSection,
        rows: [SettingsItem],
        claims: ((BrowserSettingsTarget) -> Bool)? = nil
    ) -> some View {
        modifier(
            BrowserSettingsTargetScroll(
                section: section, rows: rows, claims: claims ?? { $0.section == section }, reveal: nil))
    }

    /// Calls `reveal` when a target that `claims` takes names a section
    /// drawn hidden behind this view, so the section can appear and scroll
    /// to the target itself.
    func browserSettingsTargetReveal(
        _ section: SettingsSection,
        claims: @escaping (BrowserSettingsTarget) -> Bool,
        reveal: @escaping () -> Void
    ) -> some View {
        modifier(BrowserSettingsTargetScroll(section: section, rows: [], claims: claims, reveal: reveal))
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
