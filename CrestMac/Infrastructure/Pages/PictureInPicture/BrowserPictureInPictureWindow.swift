import AppKit
import Observation
import SwiftUI

/// One floating surface for video from either engine. Window movement and
/// resizing are presentation state; playback and source activation stay with
/// the engine that supplied the view.
@MainActor
final class BrowserPictureInPictureWindow: NSPanel {
    // MARK: - Types

    private struct Drag {
        let original: CGRect
        let visibleFrame: CGRect
        let start: CGPoint
        let horizontalEdge: CGFloat
        let verticalEdge: CGFloat
        var didResize = false
        var flick: Flick

        var resizes: Bool { horizontalEdge != 0 || verticalEdge != 0 }
    }

    private struct FrameAnimation {
        let from: CGRect
        let to: CGRect
        let startTime: CFTimeInterval
        let duration: CFTimeInterval
        let completion: @MainActor () -> Void
    }

    /// Breaks the retain cycle between `CADisplayLink` and the window.
    @MainActor
    private final class DisplayLinkTarget: NSObject {
        weak var window: BrowserPictureInPictureWindow?

        init(window: BrowserPictureInPictureWindow) {
            self.window = window
        }

        @objc func step(_ link: CADisplayLink) {
            window?.stepFrameAnimation(link)
        }
    }

    /// A control group's view, which acts on the first click even while the
    /// panel is not key, as the system's player does.
    private final class ControlHost<Content: View>: NSHostingView<Content> {
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    }

    private final class PointerSurface: NSView {
        weak var player: BrowserPictureInPictureWindow?
        var controls: [NSView] = []
        private var tracking: NSTrackingArea?

        override func layout() {
            super.layout()
            player?.layoutContent()
        }

        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            if let tracking { removeTrackingArea(tracking) }
            let next = NSTrackingArea(
                rect: .zero,
                options: [.activeAlways, .inVisibleRect, .mouseEnteredAndExited, .mouseMoved],
                owner: self)
            addTrackingArea(next)
            tracking = next
        }

        override func hitTest(_ point: NSPoint) -> NSView? {
            let local = convert(point, from: superview)
            guard bounds.contains(local) else { return nil }
            if player?.isResizePoint(local) == true { return self }
            let shown = { (control: NSView) in !control.isHidden && control.alphaValue > 0.01 }
            if player?.controlsVisible == true,
                let control = controls.first(where: { shown($0) && $0.frame.contains(local) })
            {
                return control.hitTest(local) ?? control
            }
            return self
        }

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func mouseEntered(with event: NSEvent) {
            player?.setPointerInside(true)
            updateResizeCursor(with: event)
        }
        override func mouseExited(with event: NSEvent) {
            player?.setPointerInside(false)
            if player?.drag?.resizes != true { NSCursor.arrow.set() }
        }
        override func mouseMoved(with event: NSEvent) { updateResizeCursor(with: event) }
        private func updateResizeCursor(with event: NSEvent) {
            player?.resizeCursor(at: convert(event.locationInWindow, from: nil)).set()
        }
        override func mouseDown(with event: NSEvent) {
            player?.beginDrag(with: event)
        }
        override func mouseDragged(with event: NSEvent) { player?.moveDrag(with: event) }
        override func mouseUp(with event: NSEvent) { player?.endDrag(with: event) }
        override func scrollWheel(with event: NSEvent) {
            if player?.beginSwipe(with: event) != true { super.scrollWheel(with: event) }
        }
    }

    // MARK: - Static Variables

    static let inset: CGFloat = CrestSpacing.medium
    private static let resizeMargin: CGFloat = 8
    private static let initialWidth: CGFloat = 360
    static let minimumWidth: CGFloat = 180
    private static let flyDuration: CFTimeInterval = 0.26
    private static let settleDuration: CFTimeInterval = 0.18
    /// How long a swipe waits for its next event before it ends where it is.
    private static let swipeIdleLimit: Duration = .seconds(3)
    /// A swipe that sent something this recently is still under the fingers,
    /// so a click doesn't end it.
    private static let liveSwipeGap: TimeInterval = 0.25
    private static let controlsFadeDuration: TimeInterval = 0.14
    /// How far the controls sit inside the video's edge.
    private static let controlInset: CGFloat = CrestSpacing.small
    /// The least room between the playback controls and the groups above and
    /// below them.
    private static let controlGap: CGFloat = CrestSpacing.extraSmall
    /// The events whose position the controls and the drag act on.
    private static let pointerEvents: Set<NSEvent.EventType> = [
        .leftMouseDown, .leftMouseUp, .leftMouseDragged,
        .rightMouseDown, .rightMouseUp, .rightMouseDragged,
        .otherMouseDown, .otherMouseUp, .otherMouseDragged,
        .mouseMoved, .scrollWheel,
    ]

    // MARK: - Variables

    let videoContainer = NSView()
    private let surface = PointerSurface()
    private let backdrop = NSHostingView(rootView: BrowserWindowAtmosphere(space: nil))
    /// Where the video is, which the engine reports and the controls draw.
    let playback = BrowserPictureInPicturePlayback()
    private var top: ControlHost<BrowserPictureInPictureControls.Top>?
    private var transport: NSView?
    private var timeline: NSView?
    private var controls: [NSView] { [top, transport, timeline].compactMap(\.self) }
    private var frameAppearance: BrowserDeviceAppearanceStore.PictureInPictureAppearance
    private var borderWidth: CGFloat { frameAppearance.borderWidth.rounded() }
    private var refreshPending = false
    private weak var video: NSView?
    private var aspect: CGFloat
    private var pendingAspectReconcile = false
    private var drag: Drag?
    private var swipe: Swipe?
    private var momentumGuard: MomentumGuard?
    /// Sees every scroll event, click and pointer move Crest receives from a
    /// swipe's start until its momentum is over.
    private var gestureMonitor: Any?
    private var swipeIdleTimeout: Task<Void, Never>?
    /// Where the cursor sat on the window when a swipe hid it, until it is
    /// put back on that spot.
    private var cursorOffset: CGVector?
    /// Where the pointer was on screen when a swipe hid the cursor, which
    /// tells whether a mouse moved it since.
    private var cursorLocation: CGPoint?
    private var cursorHidden = false
    private var destination: CGRect
    private var frameAnimation: FrameAnimation?
    private var displayLink: CADisplayLink?
    private var isPresenting = false
    private var pointerIsInside = false
    private var controlsVisible = false
    var onPlayback: (Bool) -> Void = { _ in }
    /// Moves within the video by an interval in seconds, back when negative.
    var onSkip: (TimeInterval) -> Void = { _ in }
    var onMinimize: () -> Void = {}
    var onRestore: () -> Void = {}
    var onToggleMute: () -> Void = {}
    var onSettings: () -> Void = {}
    var onClose: () -> Void = {}

    var restingFrame: CGRect { isPresenting || frameAnimation != nil ? destination : frame }
    /// One interaction moves or resizes the window at a time; the first wins.
    private var isInteracting: Bool { drag != nil || swipe != nil }

    /// The player takes the keyboard only from someone already in Crest, as
    /// through the Window menu. Pressing its controls from another app, or a
    /// window manager that focuses the window under the pointer, leaves the
    /// keyboard with the app in use.
    override var canBecomeKey: Bool { NSApp.isActive }
    override var canBecomeMain: Bool { false }

    // MARK: - Initializers

    init(videoSize: CGSize, restingFrame: CGRect?, sourceScreen: NSScreen?) {
        let workArea =
            NSScreen.screens.first {
                guard let restingFrame else { return false }
                return $0.frame.contains(CGPoint(x: restingFrame.midX, y: restingFrame.midY))
            }?.visibleFrame ?? sourceScreen?.visibleFrame ?? NSScreen.main?.visibleFrame
            ?? CGRect(x: 0, y: 0, width: 960, height: 640)
        let aspect = Self.aspect(of: videoSize)
        let appearance = BrowserDeviceAppearanceStore.shared.pictureInPictureAppearance
        self.aspect = aspect
        frameAppearance = appearance
        let border = appearance.borderWidth.rounded() * 2
        let maxWidth = max(1, floor(min(workArea.width, (workArea.height - border) * aspect + border)))
        let width = min(max(1, (restingFrame?.width ?? Self.initialWidth).rounded()), maxWidth)
        let maxHeight = max(1, floor(workArea.height))
        let height = min(maxHeight, max(1, floor((width - border) / aspect + border + 0.5)))
        let size = CGSize(width: width, height: height)
        let start =
            restingFrame?.origin
            ?? CGPoint(
                x: (workArea.maxX - size.width - Self.inset).rounded(),
                y: (workArea.minY + Self.inset).rounded())
        destination = Self.contained(CGRect(origin: start, size: size), in: workArea)
        super.init(
            contentRect: destination, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        title = String(localized: "Picture in Picture")
        isReleasedWhenClosed = false
        isFloatingPanel = true
        becomesKeyOnlyIfNeeded = true
        hidesOnDeactivate = false
        acceptsMouseMovedEvents = true
        level = .floating
        // Mission Control can hide the hosted video while animating ordinary
        // windows. Keep the floating panel visible through desktop switches.
        collectionBehavior = [.canJoinAllSpaces, .stationary, .participatesInCycle, .canJoinAllApplications]
        isMovable = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true

        surface.frame = CGRect(origin: .zero, size: destination.size)
        surface.player = self
        surface.wantsLayer = true
        surface.layer?.backgroundColor = NSColor.black.cgColor
        surface.layer?.masksToBounds = true
        backdrop.frame = surface.bounds
        surface.addSubview(backdrop)
        videoContainer.wantsLayer = true
        videoContainer.layer?.backgroundColor = NSColor.black.cgColor
        videoContainer.layer?.masksToBounds = true
        surface.addSubview(videoContainer)
        contentView = surface

        let actions = controlActions
        top = ControlHost(rootView: BrowserPictureInPictureControls.Top(playback: playback, actions: actions))
        transport = ControlHost(
            rootView: BrowserPictureInPictureControls.Transport(playback: playback, actions: actions))
        timeline = ControlHost(rootView: BrowserPictureInPictureControls.Timeline(playback: playback, actions: actions))
        for control in controls {
            control.alphaValue = 0
            surface.addSubview(control)
        }
        surface.controls = controls
        layoutContent()
        observeAppearance()
        observePlayback()
        NotificationCenter.default.addObserver(
            self, selector: #selector(applicationDidResignActive(_:)),
            name: NSApplication.didResignActiveNotification, object: nil)
    }

    // MARK: - Actions - Presentation

    func present(_ view: NSView, from sourceFrame: CGRect?) {
        cancelFrameAnimation()
        video = view
        let fliesFromSource =
            sourceFrame.map { !$0.isEmpty } == true
            && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if fliesFromSource, let sourceFrame {
            applyFrameWithoutActions(sourceFrame.insetBy(dx: -borderWidth, dy: -borderWidth))
            isPresenting = true
        }
        videoContainer.addSubview(view)
        view.autoresizingMask = [.width, .height]
        layoutContent()
        NSApp.addWindowsItem(self, title: title, filename: false)
        orderFrontRegardless()

        DispatchQueue.main.async { [weak self] in
            guard let self, video != nil else { return }
            if isPresenting {
                animateFrame(to: destination, duration: Self.flyDuration) { [weak self] in
                    guard let self else { return }
                    isPresenting = false
                    // WebKit acknowledges the first container resize after entry.
                    // Report the settled video bounds once the flight finishes.
                    refreshVideoSurface()
                    setPointerInside(frame.contains(NSEvent.mouseLocation))
                }
            } else {
                refreshVideoSurface()
                setPointerInside(frame.contains(NSEvent.mouseLocation))
            }
        }
    }

    func dismiss() {
        cancelFrameAnimation()
        abandonGestures()
        NSApp.removeWindowsItem(self)
        orderOut(nil)
        video?.removeFromSuperview()
        video = nil
    }

    func refreshVideoSurface() {
        guard !refreshPending, video != nil else { return }
        refreshPending = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            refreshPending = false
            guard let video, video.window === self else { return }
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            layoutContent()
            videoContainer.layoutSubtreeIfNeeded()
            video.setFrameSize(videoContainer.bounds.size)
            video.resize(withOldSuperviewSize: videoContainer.bounds.size)
            video.layer?.setNeedsLayout()
            video.layer?.layoutIfNeeded()
            video.needsDisplay = true
            CATransaction.commit()
        }
    }

    func setSourceSpace(_ space: SpaceModel?) {
        backdrop.rootView = BrowserWindowAtmosphere(space: space)
    }

    private func observeAppearance() {
        let appearance = withObservationTracking {
            BrowserDeviceAppearanceStore.shared.pictureInPictureAppearance
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeAppearance() }
        }
        guard appearance != frameAppearance else { return }
        let change = (appearance.borderWidth.rounded() - borderWidth) * 2
        frameAppearance = appearance
        if change != 0, let visible = screen?.visibleFrame {
            let previous = restingFrame
            let anchor = Self.nearestEdgeAnchor(of: previous, in: visible)
            destination = Self.resized(
                previous, to: previous.width + change, in: visible,
                horizontal: anchor.horizontal, vertical: anchor.vertical,
                borderWidth: borderWidth, aspect: aspect)
            retargetOrApplyDestination()
        }
        layoutContent()
        invalidateShadow()
        if change != 0 { refreshVideoSurface() }
    }

    private func layoutContent() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let bounds = surface.bounds
        surface.layer?.cornerRadius = frameAppearance.cornerRadius
        let showsBackdrop = borderWidth > 0
        backdrop.isHidden = !showsBackdrop
        if showsBackdrop, backdrop.frame != bounds {
            backdrop.frame = bounds
        }
        let insetVideoFrame = bounds.insetBy(dx: borderWidth, dy: borderWidth)
        let videoFrame =
            insetVideoFrame.isNull
            ? .zero
            : CGRect(
                x: insetVideoFrame.minX.rounded(),
                y: insetVideoFrame.minY.rounded(),
                width: max(0, insetVideoFrame.width.rounded()),
                height: max(0, insetVideoFrame.height.rounded())
            )
        if videoContainer.frame != videoFrame {
            videoContainer.frame = videoFrame
        }
        videoContainer.layer?.cornerRadius = frameAppearance.videoCornerRadius
        if let video, video.superview === videoContainer, video.frame != videoContainer.bounds {
            video.frame = videoContainer.bounds
        }
        layoutControls(in: bounds.insetBy(dx: Self.controlInset + borderWidth, dy: Self.controlInset + borderWidth))
        CATransaction.commit()
    }

    func setVideoSize(_ size: CGSize) {
        let next = Self.aspect(of: size)
        guard next != aspect else { return }
        aspect = next
        guard !isInteracting else {
            pendingAspectReconcile = true
            return
        }
        pendingAspectReconcile = false
        if let visible = screen?.visibleFrame {
            let previous = restingFrame
            let anchor = Self.nearestEdgeAnchor(of: previous, in: visible)
            destination = Self.resized(
                previous, to: previous.width, in: visible,
                horizontal: anchor.horizontal, vertical: anchor.vertical,
                borderWidth: borderWidth, aspect: aspect)
            retargetOrApplyDestination()
        }
    }

    private func retargetOrApplyDestination() {
        if let active = frameAnimation {
            let remaining = max(0.08, active.duration - (CACurrentMediaTime() - active.startTime))
            frameAnimation = FrameAnimation(
                from: frame,
                to: destination,
                startTime: CACurrentMediaTime(),
                duration: remaining,
                completion: active.completion
            )
        } else if !isPresenting {
            applyFrameWithoutActions(destination)
        }
    }

    private var controlActions: BrowserPictureInPictureControls.Actions {
        BrowserPictureInPictureControls.Actions(
            playPause: { [weak self] in
                guard let self else { return }
                onPlayback(!playback.isPlaying)
            },
            skip: { [weak self] interval in
                guard let self else { return }
                let target = playback.elapsed(at: Date()) + interval
                playback.moved(to: target)
                onSkip(interval)
            },
            seek: { [weak self] time in
                guard let self else { return }
                let interval = playback.interval(to: time)
                playback.moved(to: time)
                onSkip(interval)
            },
            minimize: { [weak self] in self?.onMinimize() },
            restore: { [weak self] in self?.onRestore() },
            toggleMute: { [weak self] in self?.onToggleMute() },
            settings: { [weak self] in self?.onSettings() },
            close: { [weak self] in self?.onClose() })
    }

    /// Lays the control groups out in `area`, the video's frame less a margin:
    /// Close, Return to Tab and Settings at the top's middle, playback in the
    /// middle and the timeline along the bottom. Playback stays centred while
    /// that leaves the groups room, and otherwise sits between them; a player
    /// too small for all three leaves the timeline out, then the top group.
    private func layoutControls(in area: CGRect) {
        guard let top, let transport, let timeline else { return }
        // Insetting a temporarily undersized panel can yield CGRect.null,
        // whose infinite origin must never reach a hosting view.
        guard !area.isEmpty else {
            for control in controls { control.isHidden = true }
            return
        }
        func place(_ control: NSView, in frame: CGRect, visible: Bool = true) {
            control.isHidden = !visible
            guard visible else { return }
            let frame = frame.integral
            guard frame.minX.isFinite, frame.minY.isFinite, frame.width.isFinite, frame.height.isFinite else { return }
            if control.frame != frame { control.frame = frame }
        }
        let allowedTopButtons = BrowserPictureInPictureControls.Top.maxButtons(fitting: area.width)
        if top.rootView.maxButtons != allowedTopButtons {
            top.rootView = BrowserPictureInPictureControls.Top(
                playback: playback, actions: controlActions, maxButtons: allowedTopButtons)
        }
        let upper = top.fittingSize
        let middle = transport.fittingSize
        let lowerHeight = BrowserPictureInPictureControls.Timeline.height
        var showsTop = upper.width <= area.width
        var showsTimeline = BrowserPictureInPictureControls.Timeline.shows(playback)
        // The lowest and highest playback may sit, clear of the groups shown.
        func room() -> (low: CGFloat, high: CGFloat) {
            (
                area.minY + (showsTimeline ? lowerHeight + Self.controlGap : 0),
                area.maxY - (showsTop ? upper.height + Self.controlGap : 0) - middle.height
            )
        }
        if room().low > room().high { showsTimeline = false }
        if room().low > room().high { showsTop = false }
        let (low, high) = room()
        let centred = area.midY - middle.height / 2
        let y = low <= high ? min(max(centred, low), high) : centred
        place(transport, in: CGRect(x: area.midX - middle.width / 2, y: y, width: middle.width, height: middle.height))
        place(
            top,
            in: CGRect(origin: CGPoint(x: area.midX - upper.width / 2, y: area.maxY - upper.height), size: upper),
            visible: showsTop)
        place(
            timeline, in: CGRect(x: area.minX, y: area.minY, width: area.width, height: lowerHeight),
            visible: showsTimeline)
    }

    /// Lays the controls out again when the video starts or stops offering a
    /// timeline, mute or minimize button.
    private func observePlayback() {
        withObservationTracking {
            _ = BrowserPictureInPictureControls.Timeline.shows(playback)
            _ = playback.canMute
            _ = BrowserAppPreferenceStore.shared.pausesVideoOnPictureInPictureClose
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.layoutContent()
                self?.observePlayback()
            }
        }
    }

    override func becomeKey() {
        super.becomeKey()
        updateControlVisibility()
        recalculateKeyViewLoop()
    }

    override func resignKey() {
        super.resignKey()
        updateControlVisibility()
    }

    private func setPointerInside(_ inside: Bool) {
        pointerIsInside = inside
        updateControlVisibility()
    }

    private func updateControlVisibility(animated: Bool = true) {
        let shouldShow = drag?.resizes != true && (pointerIsInside || isKeyWindow)
        guard shouldShow != controlsVisible else { return }
        controlsVisible = shouldShow
        let targetAlpha: CGFloat = shouldShow ? 1 : 0
        if animated && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = Self.controlsFadeDuration
                context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                for control in controls { control.animator().alphaValue = targetAlpha }
            }
        } else {
            for control in controls { control.alphaValue = targetAlpha }
        }
    }

    // MARK: - Actions - Frame Animation

    private func applyFrameWithoutActions(_ rect: CGRect) {
        let aligned = Self.wholePointFrame(rect)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        setFrame(aligned, display: true)
        layoutContent()
        CATransaction.commit()
    }

    private func animateFrame(
        to target: CGRect, duration: CFTimeInterval, completion: @escaping @MainActor () -> Void = {}
    ) {
        cancelFrameAnimation()
        let alignedTarget = Self.wholePointFrame(target)
        destination = alignedTarget
        let start = frame
        let reducesMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if reducesMotion || duration <= 0 || Self.framesNearlyEqual(start, alignedTarget) {
            applyFrameWithoutActions(alignedTarget)
            completion()
            return
        }
        frameAnimation = FrameAnimation(
            from: start, to: alignedTarget, startTime: CACurrentMediaTime(), duration: duration, completion: completion)
        let proxy = DisplayLinkTarget(window: self)
        let link = displayLink(target: proxy, selector: #selector(DisplayLinkTarget.step(_:)))
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    private func stepFrameAnimation(_ link: CADisplayLink) {
        guard let animation = frameAnimation else {
            cancelFrameAnimation()
            return
        }
        let elapsed = CACurrentMediaTime() - animation.startTime
        let progress = min(max(elapsed / animation.duration, 0), 1)
        // Smooth ease-out quartic curve: snappy start, silky 120 Hz deceleration,
        // and no overshoot past display edges.
        let eased = 1 - pow(1 - progress, 4)
        let current = Self.interpolatedFrame(from: animation.from, to: animation.to, progress: eased)
        if current != frame {
            applyFrameWithoutActions(current)
        }
        if progress >= 1 {
            let completion = animation.completion
            cancelFrameAnimation()
            completion()
        }
    }

    private func cancelFrameAnimation() {
        displayLink?.invalidate()
        displayLink = nil
        frameAnimation = nil
        isPresenting = false
    }

    // MARK: - Actions - Pointer

    /// Drops pointer events that carry no position. A window manager that
    /// focuses the window under the pointer posts a press and release without
    /// one; delivered, they cancel a control's press, end a drag or resize a
    /// few points in, and send the next click to the wrong view.
    override func sendEvent(_ event: NSEvent) {
        if Self.pointerEvents.contains(event.type) {
            let location = event.locationInWindow
            guard location.x.isFinite, location.y.isFinite else { return }
        }
        super.sendEvent(event)
    }

    private func isResizePoint(_ point: CGPoint) -> Bool {
        let edges = resizeEdges(at: point)
        return edges.horizontal != 0 || edges.vertical != 0
    }

    private func resizeEdges(at point: CGPoint) -> (horizontal: CGFloat, vertical: CGFloat) {
        let margin = max(Self.resizeMargin, borderWidth)
        let horizontal: CGFloat = point.x <= margin ? -1 : point.x >= surface.bounds.width - margin ? 1 : 0
        let vertical: CGFloat = point.y <= margin ? -1 : point.y >= surface.bounds.height - margin ? 1 : 0
        return (horizontal, vertical)
    }

    private func resizeCursor(at point: CGPoint) -> NSCursor {
        let (horizontal, vertical) = resizeEdges(at: point)
        let position: NSCursor.FrameResizePosition
        switch (horizontal, vertical) {
        case (-1, -1): position = .bottomLeft
        case (-1, 1): position = .topLeft
        case (1, -1): position = .bottomRight
        case (1, 1): position = .topRight
        case (-1, _): position = .left
        case (1, _): position = .right
        case (_, -1): position = .bottom
        case (_, 1): position = .top
        default: return .arrow
        }
        return .frameResize(position: position, directions: .all)
    }

    private func beginDrag(with event: NSEvent) {
        guard swipe == nil else { return }
        cancelFrameAnimation()
        showCursor(placingOnWindow: false)
        let point = surface.convert(event.locationInWindow, from: nil)
        let edges = resizeEdges(at: point)
        let start = pointerSample(for: event)
        let visibleFrame =
            screen?.visibleFrame
            ?? NSScreen.screens.first { $0.frame.contains(start.location) }?.visibleFrame
            ?? NSScreen.main?.visibleFrame
            ?? frame
        drag = Drag(
            original: frame, visibleFrame: visibleFrame, start: start.location,
            horizontalEdge: edges.horizontal, verticalEdge: edges.vertical,
            flick: Flick(start: start))
        if edges.horizontal != 0 || edges.vertical != 0 {
            updateControlVisibility()
        }
    }

    private func pointerSample(for event: NSEvent) -> PointerSample {
        // The window may have moved by the time a queued drag is delivered.
        let location = event.cgEvent?.unflippedLocation ?? convertPoint(toScreen: event.locationInWindow)
        return PointerSample(location: location, time: event.timestamp)
    }

    private func moveDrag(with event: NSEvent) {
        guard var drag else { return }
        let sample = pointerSample(for: event)
        let mouse = sample.location
        drag.flick.record(sample)
        self.drag = drag
        let dx = mouse.x - drag.start.x
        let dy = mouse.y - drag.start.y
        if drag.resizes {
            drag.didResize = true
            self.drag = drag
            let delta = Self.resizeWidthDelta(
                dx: dx, dy: dy, horizontalEdge: drag.horizontalEdge, verticalEdge: drag.verticalEdge, aspect: aspect)
            let rect = Self.resized(
                drag.original, to: drag.original.width + delta, in: drag.visibleFrame,
                horizontal: drag.horizontalEdge, vertical: drag.verticalEdge,
                borderWidth: borderWidth, aspect: aspect)
            if rect != frame {
                applyFrameWithoutActions(rect)
            }
        } else {
            setFrameOrigin(CGPoint(x: (drag.original.minX + dx).rounded(), y: (drag.original.minY + dy).rounded()))
        }
    }

    private func endDrag(with event: NSEvent) {
        guard let drag else { return }
        self.drag = nil
        let sample = pointerSample(for: event)
        let mouse = sample.location
        defer {
            let local = surface.convert(convertPoint(fromScreen: mouse), from: nil)
            (frame.contains(mouse) ? resizeCursor(at: local) : .arrow).set()
            updateControlVisibility()
        }
        if drag.resizes {
            if pendingAspectReconcile || !drag.didResize {
                pendingAspectReconcile = false
                let reconciled = Self.resized(
                    frame, to: frame.width, in: drag.visibleFrame,
                    horizontal: drag.horizontalEdge, vertical: drag.verticalEdge,
                    borderWidth: borderWidth, aspect: aspect)
                destination = reconciled
                if reconciled != frame { applyFrameWithoutActions(reconciled) }
            } else {
                // Live resize already keeps the frame aspect-locked, whole-point-aligned,
                // and clamped to its anchored edges; leave it exactly where released.
                destination = frame
            }
            refreshVideoSurface()
            return
        }
        pendingAspectReconcile = false
        guard let visible = (NSScreen.screens.first { $0.frame.contains(mouse) } ?? screen)?.visibleFrame else {
            return
        }
        let dropped = drag.original.offsetBy(dx: mouse.x - drag.start.x, dy: mouse.y - drag.start.y)
        release(dropped, velocity: drag.flick.velocity(at: sample), in: visible)
    }

    /// Lets go of a window dropped at `dropped`: a flick throws it to a corner
    /// of `visible`, otherwise it settles on screen where it was dropped.
    /// `completion` runs once it is at rest.
    private func release(
        _ dropped: CGRect, velocity: CGVector?, in visible: CGRect,
        completion: @escaping @MainActor () -> Void = {}
    ) {
        let settled = Self.resized(
            dropped, to: dropped.width, in: visible,
            borderWidth: borderWidth, aspect: aspect)
        guard let velocity else {
            if Self.framesNearlyEqual(frame, settled) {
                destination = settled
                if frame != settled { applyFrameWithoutActions(settled) }
                refreshVideoSurface()
                completion()
            } else {
                animateFrame(to: settled, duration: Self.settleDuration) { [weak self] in
                    self?.refreshVideoSurface()
                    completion()
                }
            }
            return
        }
        animateFrame(to: Self.thrown(settled, velocity: velocity, in: visible), duration: Self.flyDuration) {
            [weak self] in
            self?.refreshVideoSurface()
            completion()
        }
    }

    // MARK: - Actions - Swipe

    /// Starts a swipe from the first scroll event of a two-finger trackpad
    /// swipe or a Magic Mouse scroll over the window. Returns false for any
    /// other scroll, which goes on to AppKit.
    private func beginSwipe(with event: NSEvent) -> Bool {
        guard !isInteracting,
            Swipe.begins(
                phase: event.phase, momentumPhase: event.momentumPhase,
                hasPreciseScrollingDeltas: event.hasPreciseScrollingDeltas)
        else { return false }
        // A swipe takes the window back from a throw in flight.
        cancelFrameAnimation()
        swipe = Swipe(original: frame, time: event.timestamp)
        momentumGuard = nil
        // macOS hides the cursor only for the active app. While Crest is in
        // the background the cursor stays in view, so it isn't moved at rest.
        if NSApp.isActive {
            let cursor = NSEvent.mouseLocation
            cursorOffset = CGVector(dx: cursor.x - frame.minX, dy: cursor.y - frame.minY)
            cursorLocation = cursor
            if !cursorHidden {
                cursorHidden = true
                NSCursor.hide()
            }
        } else {
            cursorOffset = nil
            cursorLocation = nil
        }
        installGestureMonitor()
        followSwipe(event)
        return true
    }

    /// Moves the window with one scroll event of the swipe under way. Returns
    /// false for an event that isn't part of the swipe.
    @discardableResult
    private func followSwipe(_ event: NSEvent) -> Bool {
        guard var swipe else { return false }
        let step = swipe.receive(
            scrollingDelta: CGVector(dx: event.scrollingDeltaX, dy: event.scrollingDeltaY),
            phase: event.phase, momentumPhase: event.momentumPhase,
            invertedFromDevice: event.isDirectionInvertedFromDevice, time: event.timestamp)
        self.swipe = swipe
        return step.apply(to: self, at: event.timestamp)
    }

    /// Lets go of the swiped window: thrown to a corner by a fast swipe, by
    /// the mouse's rule, or settled on the screen it is mostly on. Once it
    /// rests, the cursor comes back on the spot of the window it was over.
    /// `holdingLeftovers` is for a swipe ended while its fingers may still be
    /// down, by a click or the idle timeout: the rest of that gesture is held
    /// back rather than scrolling the page.
    func endSwipe(at time: TimeInterval, throwing: Bool, holdingLeftovers: Bool = false) {
        guard let swipe else { return }
        self.swipe = nil
        swipeIdleTimeout?.cancel()
        swipeIdleTimeout = nil
        momentumGuard = MomentumGuard(endedAt: time, holdsLeftovers: holdingLeftovers)
        pendingAspectReconcile = false
        let dropped = swipe.frame
        let centre = CGPoint(x: dropped.midX, y: dropped.midY)
        // The cursor stays put, so the screen is the one the window is on. A
        // window swiped fully off every display lands on the nearest one.
        let landing =
            NSScreen.screens.first { $0.frame.contains(centre) } ?? screen
            ?? NSScreen.screens.min {
                Self.distance(from: centre, to: $0.frame) < Self.distance(from: centre, to: $1.frame)
            }
        guard let visible = landing?.visibleFrame else {
            showCursor(placingOnWindow: true)
            return
        }
        release(dropped, velocity: throwing ? swipe.velocity(at: time) : nil, in: visible) { [weak self] in
            guard let self else { return }
            showCursor(placingOnWindow: true)
            setPointerInside(frame.contains(NSEvent.mouseLocation))
            if momentumGuard == nil { removeGestureMonitor() }
        }
    }

    /// Ends a swipe whose fingers have sent nothing for a while, as when the
    /// system never delivers its end.
    func scheduleSwipeIdleTimeout() {
        swipeIdleTimeout?.cancel()
        swipeIdleTimeout = Task { @MainActor [weak self] in
            try? await Task.sleep(for: Self.swipeIdleLimit)
            guard !Task.isCancelled else { return }
            self?.endSwipe(at: ProcessInfo.processInfo.systemUptime, throwing: false, holdingLeftovers: true)
        }
    }

    /// Watches Crest's scroll events, clicks and pointer moves from a
    /// swipe's start. The window slides out from under the still cursor, so
    /// the swipe's later events and the momentum after it can reach whatever
    /// Crest shows there instead. A click, scroll or pointer move while the
    /// window is still moving gives the cursor back where it is, and a click
    /// ends a swipe that lost its end. It goes when the window rests after
    /// the momentum is over, and otherwise removes itself on the first click,
    /// scroll or pointer move after the cursor is back and the momentum guard
    /// is over.
    private func installGestureMonitor() {
        guard gestureMonitor == nil else { return }
        gestureMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [
                .scrollWheel, .leftMouseDown, .rightMouseDown, .mouseMoved, .leftMouseDragged, .rightMouseDragged,
            ]
        ) { [weak self] event in
            guard let self else { return event }
            return monitorGesture(event)
        }
    }

    private func monitorGesture(_ event: NSEvent) -> NSEvent? {
        if [.mouseMoved, .leftMouseDragged, .rightMouseDragged].contains(event.type) {
            // A mouse moved the hidden cursor during the swipe or throw, so it
            // shows where it is now rather than jumping back onto the window.
            // macOS sends these moves only to some windows; the check at rest
            // covers the rest.
            if cursorHidden, let cursorLocation, Swipe.pointerMoved(from: cursorLocation, to: NSEvent.mouseLocation) {
                showCursor(placingOnWindow: false)
            }
            if let momentumGuard, event.timestamp - momentumGuard.endedAt > MomentumGuard.span {
                self.momentumGuard = nil
            }
            if !cursorHidden, swipe == nil, momentumGuard == nil { removeGestureMonitor() }
            return event
        }
        guard event.type == .scrollWheel else {
            // A click anywhere in Crest gives the cursor back where it is, and
            // ends a swipe that lost its end where the window stands.
            showCursor(placingOnWindow: false)
            // A click during a live swipe leaves it alone; the window doesn't
            // start a drag while the swipe holds it.
            if let swipe, event.timestamp - swipe.lastEventTime < Self.liveSwipeGap { return event }
            endSwipe(at: event.timestamp, throwing: false, holdingLeftovers: true)
            if let momentumGuard, event.timestamp - momentumGuard.endedAt > MomentumGuard.span {
                self.momentumGuard = nil
            }
            if swipe == nil, momentumGuard == nil { removeGestureMonitor() }
            return event
        }
        // The monitor is installed only after the event that starts a swipe,
        // so a gesture beginning now either finds a swipe that lost its end,
        // which stops where it is, or a window still moving to rest. Either
        // way the cursor comes back where it is and the new gesture scrolls as
        // usual.
        if event.phase.contains(.began) || event.phase.contains(.mayBegin) {
            showCursor(placingOnWindow: false)
            endSwipe(at: event.timestamp, throwing: false)
        } else if swipe != nil {
            return followSwipe(event) ? nil : event
        } else if event.phase.isEmpty, event.momentumPhase.isEmpty {
            // A wheel scroll before the window rests gives the cursor back
            // where it is, and still scrolls the page.
            showCursor(placingOnWindow: false)
        }
        guard var momentumGuard else {
            if !cursorHidden { removeGestureMonitor() }
            return event
        }
        let verdict = momentumGuard.verdict(
            phase: event.phase, momentumPhase: event.momentumPhase, time: event.timestamp)
        self.momentumGuard = verdict.ends ? nil : momentumGuard
        if verdict.ends, !cursorHidden { removeGestureMonitor() }
        return verdict.swallows ? nil : event
    }

    private func removeGestureMonitor() {
        if let gestureMonitor { NSEvent.removeMonitor(gestureMonitor) }
        gestureMonitor = nil
    }

    // MARK: - Actions - Cursor

    /// Shows the cursor a swipe hid, each hide balanced by one unhide. At
    /// rest it first goes to the spot of the window it was over when the
    /// swipe started, as if it had travelled with the window, unless a mouse
    /// moved it meanwhile: then it shows where it is.
    func showCursor(placingOnWindow: Bool) {
        if placingOnWindow, let cursorOffset, let cursorLocation,
            !Swipe.pointerMoved(from: cursorLocation, to: NSEvent.mouseLocation),
            let primary = NSScreen.screens.first
        {
            let spot = CGPoint(
                x: min(max(frame.minX + cursorOffset.dx, frame.minX), frame.maxX - 1),
                y: min(max(frame.minY + cursorOffset.dy, frame.minY + 1), frame.maxY - 1))
            // Quartz places the origin at the top left of the main display.
            _ = CGWarpMouseCursorPosition(CGPoint(x: spot.x, y: primary.frame.maxY - spot.y))
            // Without this the cursor ignores the mouse for a moment after the warp.
            _ = CGAssociateMouseAndMouseCursorPosition(1)
        }
        cursorOffset = nil
        cursorLocation = nil
        guard cursorHidden else { return }
        cursorHidden = false
        NSCursor.unhide()
    }

    /// Drops every gesture without moving the window and shows the cursor,
    /// for when the window goes away.
    private func abandonGestures() {
        swipe = nil
        momentumGuard = nil
        swipeIdleTimeout?.cancel()
        swipeIdleTimeout = nil
        removeGestureMonitor()
        showCursor(placingOnWindow: false)
    }

    /// Switching apps mid-swipe leaves the window where it is and gives the
    /// cursor back where it is, since Crest may not see the swipe's end.
    @objc private func applicationDidResignActive(_ notification: Notification) {
        // Shown first, so the swipe's settling doesn't move the cursor.
        showCursor(placingOnWindow: false)
        endSwipe(at: ProcessInfo.processInfo.systemUptime, throwing: false, holdingLeftovers: true)
    }

    // MARK: - Actions - Geometry

    /// Projects a pointer delta onto the dragged edge or corner's aspect-locked
    /// ray so corner resizing is continuous everywhere without sign-flip jumps.
    static func resizeWidthDelta(
        dx: CGFloat, dy: CGFloat, horizontalEdge: CGFloat, verticalEdge: CGFloat, aspect: CGFloat
    ) -> CGFloat {
        if verticalEdge == 0 {
            return dx * horizontalEdge
        }
        if horizontalEdge == 0 {
            return dy * verticalEdge * aspect
        }
        let horizontal = dx * horizontalEdge
        let vertical = dy * verticalEdge * aspect
        let aspectSquared = aspect * aspect
        return (aspectSquared * horizontal + vertical) / (aspectSquared + 1)
    }

    /// Resizes `frame` to `width` while preserving the video's aspect ratio and
    /// keeping any anchored edge or corner pinned inside `bounds`, so hitting a
    /// display edge stops growth cleanly instead of pushing the window back in.
    static func resized(
        _ frame: CGRect, to width: CGFloat, in bounds: CGRect,
        horizontal: CGFloat = 0, vertical: CGFloat = 0,
        borderWidth: CGFloat, aspect: CGFloat
    ) -> CGRect {
        let border = borderWidth.rounded() * 2
        let availableWidth: CGFloat =
            if horizontal < 0 {
                min(bounds.width, max(0, min(frame.maxX, bounds.maxX) - bounds.minX))
            } else if horizontal > 0 {
                min(bounds.width, max(0, bounds.maxX - max(frame.minX, bounds.minX)))
            } else {
                bounds.width
            }
        let availableHeight: CGFloat =
            if vertical < 0 {
                min(bounds.height, max(0, min(frame.maxY, bounds.maxY) - bounds.minY))
            } else if vertical > 0 {
                min(bounds.height, max(0, bounds.maxY - max(frame.minY, bounds.minY)))
            } else {
                bounds.height
            }

        // Keep window dimensions on whole points so QuartzCore's flipped
        // autoresizing layer never accumulates ceil() drift on fractional steps.
        let screenMaximum = min(bounds.width, (bounds.height - border) * aspect + border)
        let anchoredMaximum = min(availableWidth, (availableHeight - border) * aspect + border)
        let maximum = max(border + 1, min(screenMaximum, anchoredMaximum))
        let minimum = min(Self.minimumWidth, maximum)
        let alignedMaximum = max(1, floor(maximum))
        let alignedMinimum = min(alignedMaximum, ceil(minimum))

        let rawWidth = min(max(alignedMinimum, width), alignedMaximum)
        let w = min(max(alignedMinimum, rawWidth.rounded()), alignedMaximum)
        let rawHeight = (w - border) / aspect + border
        let maxHeight = max(1, floor(availableHeight))
        let h = min(maxHeight, max(1, floor(rawHeight + 0.5)))

        let x: CGFloat =
            if horizontal < 0 {
                frame.maxX - w
            } else if horizontal > 0 {
                frame.minX
            } else {
                (frame.midX - w / 2).rounded()
            }
        let y: CGFloat =
            if vertical < 0 {
                frame.maxY - h
            } else if vertical > 0 {
                frame.minY
            } else {
                (frame.midY - h / 2).rounded()
            }
        return Self.contained(CGRect(x: x, y: y, width: w, height: h), in: bounds)
    }

    /// The corner of `visible` a throw at `velocity` sends `settled` to. An
    /// axis the throw barely moves along keeps the half of the screen the
    /// window is on.
    private static func thrown(_ settled: CGRect, velocity: CGVector, in visible: CGRect) -> CGRect {
        let horizontal = abs(velocity.dx) >= abs(velocity.dy) * 0.25 ? velocity.dx > 0 : settled.midX > visible.midX
        let vertical = abs(velocity.dy) >= abs(velocity.dx) * 0.25 ? velocity.dy > 0 : settled.midY > visible.midY
        let x = horizontal ? visible.maxX - settled.width - Self.inset : visible.minX + Self.inset
        let y = vertical ? visible.maxY - settled.height - Self.inset : visible.minY + Self.inset
        return Self.contained(CGRect(origin: CGPoint(x: x, y: y), size: settled.size), in: visible)
    }

    private static func nearestEdgeAnchor(of frame: CGRect, in bounds: CGRect) -> (
        horizontal: CGFloat, vertical: CGFloat
    ) {
        let threshold = Self.inset * 2
        let horizontal: CGFloat =
            if abs(bounds.maxX - frame.maxX) <= threshold {
                -1
            } else if abs(frame.minX - bounds.minX) <= threshold {
                1
            } else {
                0
            }
        let vertical: CGFloat =
            if abs(bounds.maxY - frame.maxY) <= threshold {
                -1
            } else if abs(frame.minY - bounds.minY) <= threshold {
                1
            } else {
                0
            }
        return (horizontal, vertical)
    }

    private static func framesNearlyEqual(_ a: CGRect, _ b: CGRect) -> Bool {
        abs(a.minX - b.minX) <= 0.5
            && abs(a.minY - b.minY) <= 0.5
            && abs(a.width - b.width) < 0.5
            && abs(a.height - b.height) < 0.5
    }

    /// Rounds `rect`'s dimensions to whole points while keeping its center
    /// aligned, so the hosted video layer never receives fractional bounds.
    private static func wholePointFrame(_ rect: CGRect) -> CGRect {
        let width = max(1, rect.width.rounded())
        let height = max(1, rect.height.rounded())
        let x = rect.width == width ? rect.minX : (rect.midX - width / 2).rounded()
        let y = rect.height == height ? rect.minY : (rect.midY - height / 2).rounded()
        return CGRect(x: x, y: y, width: width, height: height)
    }

    /// Interpolates between `from` and `to` at `progress`, keeping dimensions on
    /// whole points so the hosted video surface never receives fractional bounds
    /// during animation.
    static func interpolatedFrame(from: CGRect, to: CGRect, progress: CGFloat) -> CGRect {
        let clamped = min(max(progress, 0), 1)
        if clamped >= 1 {
            return wholePointFrame(to)
        }
        let width = max(1, (from.width + (to.width - from.width) * clamped).rounded())
        let height = max(1, (from.height + (to.height - from.height) * clamped).rounded())
        let midX = from.midX + (to.midX - from.midX) * clamped
        let midY = from.midY + (to.midY - from.midY) * clamped
        return CGRect(
            x: (midX - width / 2).rounded(),
            y: (midY - height / 2).rounded(),
            width: width,
            height: height
        )
    }

    static func contained(_ rect: CGRect, in bounds: CGRect) -> CGRect {
        let aligned = wholePointFrame(rect)
        return CGRect(
            x: max(bounds.minX, min(aligned.minX, bounds.maxX - aligned.width)),
            y: max(bounds.minY, min(aligned.minY, bounds.maxY - aligned.height)),
            width: aligned.width, height: aligned.height)
    }

    private static func aspect(of size: CGSize) -> CGFloat {
        guard size.width.isFinite, size.height.isFinite, size.width > 0, size.height > 0 else { return 16.0 / 9.0 }
        return size.width / size.height
    }
}
