import Dispatch
import Observation
import SwiftUI
import UIKit
import UniformTypeIdentifiers
import WebKit

/// Keep runOpenPanelWith unimplemented here. WebKit's native upload flow
/// offers Photos, camera and Files according to the input's attributes and
/// retains upload copies for the content view's lifetime.
extension MobileBrowserPage: WKUIDelegate {
    func webView(
        _ webView: WKWebView,
        contextMenuConfigurationForElement elementInfo: WKContextMenuElementInfo,
        completionHandler: @escaping @MainActor (UIContextMenuConfiguration?) -> Void
    ) {
        contextMenuPreviewCommit = nil
        guard elementInfo.linkURL != nil, linkPeekPressCoordinator.phase.holdsLink else {
            answerContextMenu(for: elementInfo, in: webView, completionHandler: completionHandler)
            return
        }
        // A held link opens Peek, not WebKit's link menu, which iPadOS asks
        // for even on a link without its callout. A press still deciding holds
        // the question until it does.
        linkPeekPressCoordinator.whenSettled { [weak self] opensPeek in
            guard let self else {
                completionHandler(nil)
                return
            }
            guard opensPeek else {
                answerContextMenu(for: elementInfo, in: webView, completionHandler: completionHandler)
                return
            }
            completionHandler(UIContextMenuConfiguration(identifier: nil, previewProvider: nil, actionProvider: nil))
            DispatchQueue.main.async { [weak self] in self?.dismissLinkMenu() }
        }
    }

    /// WebKit's menu for the element a person pressed: a link's with its live
    /// preview and the Spaces it can open in, and WebKit's own for the rest.
    private func answerContextMenu(
        for elementInfo: WKContextMenuElementInfo,
        in webView: WKWebView,
        completionHandler: @escaping @MainActor (UIContextMenuConfiguration?) -> Void
    ) {
        guard webView === self.webView, let url = elementInfo.linkURL, let window = webView.window,
            !linkMenuRows(for: url).isEmpty
        else {
            // WebKit supplies image and detected-data previews and their actions.
            completionHandler(nil)
            return
        }
        let generation = committedNavigationCount
        let isCurrent: () -> Bool = { [weak self, weak window] in
            guard let self, let window else { return false }
            return self.webView.window === window && committedNavigationCount == generation
                && !linkMenuRows(for: url).isEmpty
        }
        let choose: (MenuChoice) -> Void = { [weak self] choice in
            guard isCurrent() else { return }
            self?.choose(choice)
        }
        // Tapping the preview opens the link as its first row does.
        let opening = PageContentMenuChoice(
            pageID: corePage.id, linkURL: url.absoluteString, selectionText: nil, action: .currentSpace)
        contextMenuPreviewCommit = { choose(.pageContentMenuChoice(opening)) }
        completionHandler(
            UIContextMenuConfiguration(
                identifier: nil,
                previewProvider: { [weak self] in
                    guard isCurrent(), let self, linkPeekPressCoordinator.phase != .committed else { return nil }
                    return MobileBrowserLinkPreviewController(
                        url: url, source: self.webView, isCurrent: isCurrent
                    )
                }
            ) { [weak self] suggested in
                // The press opened Peek while WebKit was preparing its menu.
                if self?.linkPeekPressCoordinator.phase == .committed { return UIMenu(children: []) }
                guard let self, isCurrent() else { return UIMenu(children: suggested) }
                let rows = CoreUIKitMenu(
                    rows: linkMenuRows(for: url), displayScale: window.traitCollection.displayScale, choose: choose)
                return UIMenu(children: [UIMenu(options: .displayInline, children: rows.elements())] + suggested)
            })
    }

    /// Crest's rows for the link to `url`, as the core offers them now.
    private func linkMenuRows(for url: URL) -> [MenuRow] {
        contentMenu(link: url)?.leading ?? []
    }

    /// WebKit asked for a held link's menu before the press opened Peek, as
    /// iPadOS does when the press begins; the menu closes as it opens.
    func webView(_ webView: WKWebView, contextMenuWillPresentForElement elementInfo: WKContextMenuElementInfo) {
        guard elementInfo.linkURL != nil, linkPeekPressCoordinator.phase == .committed else { return }
        DispatchQueue.main.async { [weak self] in self?.dismissLinkMenu() }
    }

    func webView(
        _ webView: WKWebView,
        contextMenuForElement elementInfo: WKContextMenuElementInfo,
        willCommitWithAnimator animator: any UIContextMenuInteractionCommitAnimating
    ) {
        guard webView === self.webView, let commit = contextMenuPreviewCommit else { return }
        animator.addCompletion(commit)
    }

    func webView(_ webView: WKWebView, contextMenuDidEndForElement elementInfo: WKContextMenuElementInfo) {
        contextMenuPreviewCommit = nil
    }

    /// Returns the popup's web view built from WebKit's own configuration, which
    /// is what keeps `window.open()` non-null, `window.opener` connected, and
    /// `about:blank` popups writable. The page offers the popup to the core,
    /// which decides where it shows; Crest never loads that web view itself:
    /// WebKit drives the navigation it already scheduled. A popup the core
    /// refuses gets no window, and never a tab of its own.
    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        recordAcceptedPopup()
        let foreground = corePage.selectsOpenedWindow(gesture: navigationAction.linkGesture)
        let webKitPage = webKitPage
        let request = navigationAction.request
        return popupCoordinator.resolveOpen(for: navigationAction, currentURL: webView.url) { _ in
            webKitPage.offer(WebKitPopup(configuration: configuration), for: request, foreground: foreground)
        }
    }

    /// WebKit reports native picture-in-picture only to the UI delegate. The
    /// page's residency reads it back through its engine.
    @objc(_webView:hasVideoInPictureInPictureDidChange:)
    func webView(_ webView: WKWebView, hasVideoInPictureInPictureDidChange isActive: Bool) {
        webKitEngine?.hasVideoInPictureInPicture = isActive
        refreshMediaActivity()
    }
}
