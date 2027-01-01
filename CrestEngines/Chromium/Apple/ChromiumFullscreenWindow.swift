#if CREST_CHROMIUM_HOST
    import SwiftUI

    /// Only the engine view travels. Its host can leave and rejoin the original
    /// window as the person switches tabs without hiding the fullscreen page.
    @MainActor
    final class ChromiumFullscreenWindow: NSWindow, BrowserFullscreenShortcutTarget {
        // MARK: - Types

        private struct FullscreenOverlay: View {
            let page: BrowserPage
            weak var window: ChromiumFullscreenWindow?

            var body: some View {
                VStack(alignment: .trailing, spacing: 0) {
                    BrowserFullscreenPermission(page: page)
                    if page.isFindPresented {
                        BrowserFindBar(page: page, isPageActive: true)
                            .onDisappear {
                                guard let window, window.isKeyWindow, let renderer = window.rendererView else { return }
                                window.makeFirstResponder(renderer)
                            }
                    }
                }
            }
        }

        // MARK: - Variables

        private(set) weak var sourceWindow: BrowserMacWindow?
        private weak var sourceSurface: ChromiumNativePageView?

        private weak var rendererView: NSView?
        var hasRenderer: Bool { rendererView != nil }
        private weak var loadingLabel: NSView?
        private weak var exitButton: NSView?
        private let pagePreview = NSImageView()
        private var isPreviewCapturePending = false
        private var sourcePlaceholder: NSView?
        private var shouldRestoreMoveToActiveSpace = false
        private var isEnteringFullscreen = false
        private var isExitingFullscreen = false
        private(set) var isSourceClosing = false
        private var pendingPageRestore: (() -> Void)?

        override var canBecomeKey: Bool { true }

        var fullscreenSourceWindow: NSWindow? { sourceWindow }

        var fullscreenShortcutPage: BrowserPage? {
            guard !isSourceClosing, !isExitingFullscreen, pendingPageRestore == nil, rendererView?.window === self
            else { return nil }
            return sourceSurface?.page?.pageHost
        }

        private var isWaitingForFullscreenFrame: Bool {
            !isSourceClosing && loadingLabel != nil && !isEnteringFullscreen && !isExitingFullscreen
                && pendingPageRestore == nil
        }

        var extensionPopupAnchor: BrowserExtensionPopupAnchor {
            let inset = BrowserRootMetrics.noticeInset
            let point = CGPoint(x: frame.maxX - inset, y: frame.maxY - inset - (screen?.safeAreaInsets.top ?? 0))
            return BrowserExtensionPopupAnchor(screenPoint: point, sourceWindow: self)
        }

        // MARK: - Initializers

        init(sourceWindow: BrowserMacWindow, sourceSurface: ChromiumNativePageView) {
            self.sourceWindow = sourceWindow
            self.sourceSurface = sourceSurface
            // Size the backing window as well as the renderer before Chromium
            // presents. Resizing it during the Space switch can replace the surface.
            let screenFrame = sourceWindow.screen?.frame ?? sourceWindow.frame
            super.init(
                contentRect: screenFrame, styleMask: [.borderless, .resizable], backing: .buffered, defer: false)
            isReleasedWhenClosed = false
            isRestorable = false
            // Leave the backing clear while AppKit slides the new Space into view.
            isOpaque = false
            backgroundColor = .clear
            // Order the player over its source before asking for a Space of
            // its own. A primary window would first switch to the desktop.
            collectionBehavior =
                sourceWindow.styleMask.contains(.fullScreen) ? [.fullScreenAuxiliary] : [.fullScreenPrimary]
            tabbingMode = .disallowed
            delegate = self
        }

        // MARK: - Actions - Presentation

        // Reservation runs before Chromium applies the fullscreen layout.
        // By the time it reports entry, the page may already show just the player.
        func captureSourcePage() {
            guard let page = sourceSurface?.page?.pageHost else { return }
            isPreviewCapturePending = true
            page.enginePage.capture(width: 640) { [weak self] data in
                guard let self, isPreviewCapturePending else { return }
                if let data { pagePreview.image = NSImage(data: data) }
                isPreviewCapturePending = false
                if rendererView != nil { beginEntry() }
            }
        }

        func present(_ renderer: NSView) {
            rendererView = renderer
            guard isPreviewCapturePending else {
                beginEntry()
                return
            }
            // Keep the source attached while the copy is pending. Recover if its reply is lost.
            DispatchQueue.main.asyncAfter(deadline: .now() + .seconds(2)) { [weak self] in
                guard let self, isPreviewCapturePending, rendererView != nil else { return }
                isPreviewCapturePending = false
                beginEntry()
            }
        }

        private func beginEntry() {
            guard !isSourceClosing, sourcePlaceholder == nil, let renderer = rendererView, let sourceSurface else {
                return
            }
            guard sourceSurface.window === sourceWindow, renderer.superview === sourceSurface else {
                sourceSurface.page?.fullscreenEntryFailed(self)
                return
            }
            let placeholder = NSView(frame: sourceSurface.bounds)
            sourcePlaceholder = placeholder
            placeholder.autoresizingMask = [.width, .height]
            pagePreview.frame = placeholder.bounds
            pagePreview.imageScaling = .scaleAxesIndependently
            pagePreview.autoresizingMask = [.width, .height]
            placeholder.addSubview(pagePreview)
            addBlur(to: placeholder)
            let button = NSHostingView(
                rootView: Button("Exit Full Screen", systemImage: "arrow.down.right.and.arrow.up.left") {
                    [weak self] in
                    self?.requestDocumentExit()
                }
                .buttonStyle(.crestPrimary)
                .controlSize(.extraLarge)
                .padding()
            )
            let label = NSHostingView(
                rootView: Text("Loading Full Screen…")
                    .font(.headline)
                    .foregroundStyle(CrestBrandPalette.paper)
                    .padding()
            )
            loadingLabel = label
            exitButton = button
            button.isHidden = true
            label.translatesAutoresizingMaskIntoConstraints = false
            placeholder.addSubview(label)
            button.translatesAutoresizingMaskIntoConstraints = false
            placeholder.addSubview(button)
            NSLayoutConstraint.activate([
                label.centerXAnchor.constraint(equalTo: placeholder.centerXAnchor),
                label.centerYAnchor.constraint(equalTo: placeholder.centerYAnchor),
                button.centerXAnchor.constraint(equalTo: placeholder.centerXAnchor),
                button.centerYAnchor.constraint(equalTo: placeholder.centerYAnchor),
            ])
            sourceSurface.addSubview(placeholder)
            renderer.window?.makeFirstResponder(nil)
            renderer.removeFromSuperview()
            let fullscreenContent = NSView(frame: NSRect(origin: .zero, size: frame.size))
            fullscreenContent.clipsToBounds = true
            fullscreenContent.wantsLayer = true
            fullscreenContent.layer?.masksToBounds = true
            renderer.wantsLayer = true
            renderer.frame = fullscreenContent.bounds
            renderer.autoresizingMask = [.width, .height]
            fullscreenContent.addSubview(renderer)
            if let page = sourceSurface.page?.pageHost {
                let overlay = NSHostingView(
                    rootView: FullscreenOverlay(page: page, window: self).pagePermissionHost(
                        page.sitePermissionRequests))
                BrowserFullscreenWindowPermission.mount(overlay, on: fullscreenContent)
            }
            contentView = fullscreenContent
            alphaValue = 0
            if let screenFrame = sourceWindow?.screen?.frame, frame != screenFrame {
                setFrame(screenFrame, display: false, animate: false)
            }
            // Otherwise closing a separate DevTools window can bring the
            // Quick Window's placeholder into the player's Space.
            if let sourceWindow, sourceWindow.collectionBehavior.contains(.moveToActiveSpace) {
                sourceWindow.collectionBehavior.remove(.moveToActiveSpace)
                shouldRestoreMoveToActiveSpace = true
            }
            makeKeyAndOrderFront(nil)
            makeFirstResponder(renderer)
            preparePlayer()
        }

        private func addBlur(to placeholder: NSView) {
            let blur = NSVisualEffectView(frame: placeholder.bounds)
            blur.blendingMode = .withinWindow
            blur.material = .hudWindow
            blur.state = .active
            blur.autoresizingMask = [.width, .height]
            placeholder.addSubview(blur)
        }

        // If AppKit is already switching Spaces, keep the renderer in place
        // until that transition finishes. Otherwise just close the player.
        func restoreAfterExit(_ restorePage: @escaping () -> Void) {
            pendingPageRestore = restorePage
            if !isEnteringFullscreen, !isExitingFullscreen { completeExit() }
        }

        // AppKit can move the player back to the desktop before it announces
        // fullscreen exit. A disposed page may never receive that notification.
        func hideForSourceClose() {
            isSourceClosing = true
            animationBehavior = .none
            alphaValue = 0
        }

        // The fullscreen window may be on another Space. Exit through the
        // document first so Chromium releases exclusive access there.
        func requestDocumentExit() {
            guard !isExitingFullscreen else { return }
            // A closing Peek may still be on Chromium's event stack.
            DispatchQueue.main.async { [weak self] in
                guard let self, !isExitingFullscreen, let page = sourceSurface?.page, page.hasFullscreenWindow else {
                    return
                }
                if !page.exitContentFullscreen() { requestExit() }
            }
        }

        private func requestExit() {
            guard !isEnteringFullscreen, !isExitingFullscreen, styleMask.contains(.fullScreen) else { return }
            toggleFullScreen(nil)
        }

        private func completeExit() {
            let restorePage = pendingPageRestore
            pendingPageRestore = nil
            restorePage?()
        }

        func finish() {
            rendererView = nil
            loadingLabel = nil
            pendingPageRestore = nil
            delegate = nil
            // Let AppKit choose the next key window and Space.
            orderOut(nil)
            close()
            if shouldRestoreMoveToActiveSpace {
                sourceWindow?.collectionBehavior.insert(.moveToActiveSpace)
                shouldRestoreMoveToActiveSpace = false
            }
            sourcePlaceholder?.removeFromSuperview()
            sourcePlaceholder = nil
            contentView = nil
        }

        // MARK: - Actions - Playback

        // Keep the player on the source Space until Chromium presents at the
        // destination size. A cancelled request must never switch Spaces later.
        private func preparePlayer() {
            guard let rendererView, let contentView else { return }
            contentView.lay(rendererView, over: contentView.bounds)
            rendererView.layoutSubtreeIfNeeded()
            observePlayerFrame()
            // A replaced surface can drop its one-shot presentation callback.
            // Re-arm it once on the current compositor without extending the deadline.
            DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(500)) { [weak self] in
                guard let self, isWaitingForFullscreenFrame else { return }
                DiagnosticLog.pages.notice("Retrying fullscreen frame observation")
                observePlayerFrame()
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + .seconds(2)) { [weak self] in
                guard let self, isWaitingForFullscreenFrame else { return }
                DiagnosticLog.pages.notice("Fullscreen frame presentation timed out")
                sourceSurface?.page?.fullscreenEntryFailed(self)
            }
        }

        private func observePlayerFrame() {
            guard let size = contentView?.bounds.size else { return }
            sourceSurface?.page?.observeFullscreenFrame(size: size) { [weak self] in
                guard let self, isWaitingForFullscreenFrame, contentView?.bounds.size == size else { return }
                isEnteringFullscreen = true
                collectionBehavior = [.fullScreenPrimary]
                toggleFullScreen(nil)
            }
        }
    }

    extension ChromiumFullscreenWindow: NSWindowDelegate {
        // MARK: - Actions - Window delegate

        func customWindowsToEnterFullScreen(for window: NSWindow) -> [NSWindow]? { [self] }

        func window(_ window: NSWindow, startCustomAnimationToEnterFullScreenWithDuration duration: TimeInterval) {
            guard !isSourceClosing, pendingPageRestore == nil, !isExitingFullscreen, let layer = contentView?.layer
            else { return }
            if duration > 0, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                // AppKit can anchor the content layer at a corner. Keep the screen center fixed.
                let scale = CrestMotion.entranceScale
                let dx = (0.5 - layer.anchorPoint.x) * layer.bounds.width * (1 - scale)
                let dy = (0.5 - layer.anchorPoint.y) * layer.bounds.height * (1 - scale)
                let initialTransform = CATransform3DScale(CATransform3DMakeTranslation(dx, dy, 0), scale, scale, 1)
                let zoom = CABasicAnimation(keyPath: "sublayerTransform")
                zoom.fromValue = NSValue(caTransform3D: initialTransform)
                zoom.toValue = NSValue(caTransform3D: CATransform3DIdentity)
                zoom.duration = duration
                let fade = CABasicAnimation(keyPath: "opacity")
                fade.fromValue = 0
                fade.toValue = 1
                fade.duration = duration
                let entryAnimation = CAAnimationGroup()
                entryAnimation.animations = [zoom, fade]
                entryAnimation.duration = duration
                entryAnimation.timingFunction = CAMediaTimingFunction(name: .easeOut)
                layer.add(entryAnimation, forKey: "fullscreenEntry")
            }
            alphaValue = 1
        }

        func windowDidEnterFullScreen(_ notification: Notification) {
            isEnteringFullscreen = false
            if pendingPageRestore != nil {
                DispatchQueue.main.async { [weak self] in self?.completeExit() }
                return
            }
            guard !isSourceClosing else { return }
            contentView?.layer?.removeAnimation(forKey: "fullscreenEntry")
            alphaValue = 1
            backgroundColor = .black
            isOpaque = true
            loadingLabel?.removeFromSuperview()
            loadingLabel = nil
            exitButton?.isHidden = false
        }

        func windowDidFailToEnterFullScreen(_ window: NSWindow) {
            isEnteringFullscreen = false
            // AppKit will not deliver a did-exit notification for failed entry.
            sourceSurface?.page?.fullscreenEntryFailed(self)
        }

        func customWindowsToExitFullScreen(for window: NSWindow) -> [NSWindow]? { [self] }

        func window(_ window: NSWindow, startCustomAnimationToExitFullScreenWithDuration duration: TimeInterval) {
            // AppKit requires this callback to suppress its default zoom. The window is already hidden.
        }

        func windowWillExitFullScreen(_ notification: Notification) {
            isExitingFullscreen = true
            alphaValue = 0
        }

        func windowDidExitFullScreen(_ notification: Notification) {
            isEnteringFullscreen = false
            isExitingFullscreen = false
            // Let Chromium observe the transition before changing window routing.
            DispatchQueue.main.async { [weak self] in self?.completeExit() }
        }

        func windowDidFailToExitFullScreen(_ window: NSWindow) {
            if !isSourceClosing { alphaValue = 1 }
            isExitingFullscreen = false
            completeExit()
        }

        func windowShouldClose(_ sender: NSWindow) -> Bool {
            requestDocumentExit()
            return false
        }
    }
#endif
