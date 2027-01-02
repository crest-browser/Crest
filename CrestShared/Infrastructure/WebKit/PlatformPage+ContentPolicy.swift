import WebKit

extension BrowserPlatformPage {
    func applyContentBlocking(
        policy: ContentBlockingPolicy,
        balancedRuleLists: [WKContentRuleList],
        activation: BrowserContentRuleListActivation = .onNextNavigation
    ) {
        guard let page = webKitEnginePage else { return }
        page.contentRuleSession.apply(
            policy: policy,
            balancedRuleLists: balancedRuleLists,
            to: page.webView,
            reloadsImmediately: activation == .immediately && page.webView.url != nil
        )
    }

    func applyContentBlocking(
        policy: ContentBlockingPolicy,
        balancedRuleList: WKContentRuleList?,
        activation: BrowserContentRuleListActivation = .onNextNavigation
    ) {
        applyContentBlocking(
            policy: policy,
            balancedRuleLists: balancedRuleList.map { [$0] } ?? [],
            activation: activation
        )
    }
}
