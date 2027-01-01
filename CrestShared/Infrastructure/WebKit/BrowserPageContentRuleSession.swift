import Observation
import WebKit

/// Owns only Crest's rules on a controller that may also carry extension rules.
/// The page's Space decides whether it blocks, and the site it shows may have
/// blocking turned off: `blocksSite` asks the core about a site, and a main-frame
/// navigation to another site swaps the rules before the page loads it.
@Observable
@MainActor
final class BrowserPageContentRuleSession {
    /// The longest a page waits for the first rules. WebKit compiles every
    /// list again after it changes, which takes seconds with the usual lists.
    private static let longestWait = Duration.seconds(2)

    private(set) var isActive: Bool
    @ObservationIgnored private(set) var ruleLists: [WKContentRuleList]
    /// Whether the page's Space blocks at a URL's site.
    @ObservationIgnored private let blocksSite: @MainActor (URL?) -> Bool
    /// What the page's Space last applied, which a navigation re-applies for
    /// the site it goes to.
    @ObservationIgnored private var policy: ContentBlockingPolicy?
    @ObservationIgnored private var balancedRuleLists: [WKContentRuleList] = []

    /// Whether the wait ran out or the compile failed, so the page loaded
    /// without rules and loads once more when they are ready.
    @ObservationIgnored private var loadedUnprotected = false
    @ObservationIgnored private var waiting: (task: Task<Void, Never>, resume: @MainActor (Bool) -> Void)?

    init(ruleLists: [WKContentRuleList], blocksSite: @escaping @MainActor (URL?) -> Bool) {
        self.ruleLists = ruleLists
        self.blocksSite = blocksSite
        isActive = !ruleLists.isEmpty
    }

    /// Hold only the first protected navigation, and only for a moment. A new
    /// request or Stop retires that decision without cancelling the compile
    /// shared by other pages.
    func prepare(
        for url: URL?, in binding: WebKitEngineBinding?,
        resume: @escaping @MainActor (Bool) -> Void
    ) {
        cancelPendingNavigation()
        guard balancedRuleLists.isEmpty, policy != .off, url?.webScheme != nil, let binding,
            let core = binding.core, core.state.contentBlockingPolicy.blocksContent
        else { return resume(true) }
        let rules = binding.contentRules
        if let lists = rules.balancedRuleLists {
            balancedRuleLists = lists
            policy = core.state.contentBlockingPolicy
            loadedUnprotected = false
            return resume(true)
        }
        guard rules.isAwaitingFirstLists, !loadedUnprotected, blocksSite(url) else { return resume(true) }
        let task = Task { [weak self] in
            await rules.prepare(within: Self.longestWait)
            guard !Task.isCancelled else { return }
            guard let self else { return resume(false) }
            waiting = nil
            guard let lists = rules.balancedRuleLists else {
                loadedUnprotected = true
                return resume(true)
            }
            balancedRuleLists = lists
            policy = core.state.contentBlockingPolicy
            resume(true)
        }
        waiting = (task, resume)
    }

    func cancelPendingNavigation() {
        guard let pending = waiting else { return }
        waiting = nil
        pending.task.cancel()
        pending.resume(false)
    }

    /// A list refresh takes effect on the next navigation unless the user
    /// explicitly changed protection for this page. Never discard a form just
    /// because the filter lists were updated. A page that loaded before
    /// any rules were ready loads once more with its first ones.
    func apply(
        policy: ContentBlockingPolicy,
        balancedRuleLists: [WKContentRuleList],
        to webView: WKWebView,
        reloadsImmediately: Bool
    ) {
        self.policy = policy
        self.balancedRuleLists = balancedRuleLists
        let loadsAgain = loadedUnprotected && !balancedRuleLists.isEmpty && webView.url != nil
        if !balancedRuleLists.isEmpty { loadedUnprotected = false }
        install(for: webView.url, in: webView, reloadsImmediately: reloadsImmediately || loadsAgain)
    }

    /// Gives a main-frame navigation to `url` the rules of its site before the
    /// page loads it.
    func navigating(to url: URL, in webView: WKWebView) {
        guard policy != nil else { return }
        install(for: url, in: webView, reloadsImmediately: false)
    }

    private func install(for url: URL?, in webView: WKWebView, reloadsImmediately: Bool) {
        let blocks = policy?.blocksContent == true && blocksSite(url)
        let desired = blocks ? balancedRuleLists : []
        guard
            ruleLists.count != desired.count
                || !zip(ruleLists, desired).allSatisfy({ $0 === $1 })
        else { return }

        let controller = webView.configuration.userContentController
        for ruleList in ruleLists {
            controller.remove(ruleList)
        }
        for ruleList in desired {
            controller.add(ruleList)
        }
        ruleLists = desired
        isActive = !desired.isEmpty
        if reloadsImmediately { webView.reload() }
    }
}
