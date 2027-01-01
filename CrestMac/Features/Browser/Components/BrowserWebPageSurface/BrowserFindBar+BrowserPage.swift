extension BrowserFindBar {
    init(page: BrowserPage, isPageActive: Bool) {
        var port = BrowserFindPort(page: page)
        port.matches = { page.findMatches }
        port.focusesQueryField = { page.findFocusesQueryField }
        self.init(port: port, capabilities: BrowserInteractionCapabilities(), isPageActive: isPageActive)
    }
}
