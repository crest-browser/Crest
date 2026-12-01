import AppKit
import QuartzCore

/// The initial page backdrop, its one shimmer pass, and the real progress
/// hairline. Core Animation interpolates presentation between engine updates.
final class BrowserPageLoadingCoverView: NSView {
    // MARK: - Static Variables

    private static let cueDelay: Duration = .milliseconds(180)
    private static let shimmerDuration: TimeInterval = 1.32
    private static let progressHeight: CGFloat = 2
    private static let textureWidth = 256
    private static let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

    // MARK: - Types

    enum Phase {
        case idle
        case waiting
        case painted
    }

    struct Appearance: Equatable {
        let canvas: CGColor
        let shimmer: CGColor
        let accent: CGColor
        let reduceMotion: Bool
        let reduceTransparency: Bool

        var allowsDissolve: Bool { !reduceMotion && !reduceTransparency }
    }

    // MARK: - Variables

    private let clipLayer = CALayer()
    private let canvasLayer = CALayer()
    private let shimmerTrack = CALayer()
    private let shimmerLayer = CALayer()
    private let progressLayer = CALayer()
    private var cueTask: Task<Void, Never>?
    private var pageID: UUID?
    private var generation = 0
    private var phase = Phase.idle
    private var coverAppearance: Appearance?
    private var progress: CGFloat = 0
    private var showsProgress = false
    private var loadingAccessibilityLabel: String?

    override var isFlipped: Bool { true }

    // MARK: - Initializers

    override init(frame: NSRect) {
        super.init(frame: frame)
        layer = clipLayer
        wantsLayer = true
        clipLayer.masksToBounds = true
        clipLayer.addSublayer(canvasLayer)
        clipLayer.addSublayer(progressLayer)
        canvasLayer.allowsGroupOpacity = true
        canvasLayer.isOpaque = true
        canvasLayer.addSublayer(shimmerTrack)
        shimmerTrack.addSublayer(shimmerLayer)
        // The track maps one horizontal unit to the pane's width. The pass
        // stays the same fraction across the pane even when it resizes.
        shimmerTrack.anchorPoint = .zero
        shimmerTrack.bounds = CGRect(x: 0, y: 0, width: 1, height: 1)
        shimmerLayer.anchorPoint = .zero
        shimmerLayer.bounds = CGRect(x: 0, y: 0, width: 2, height: 1)
        shimmerLayer.contentsGravity = .resize
        shimmerLayer.isOpaque = true
        progressLayer.anchorPoint = .zero
        canvasLayer.opacity = 0
        progressLayer.opacity = 0
        setAccessibilityRole(.staticText)
    }

    required init?(coder: NSCoder) { nil }

    // MARK: - Actions - Presentation

    func present(_ phase: Phase, pageID: UUID, appearance: Appearance, progress: CGFloat) {
        guard
            self.pageID != pageID || self.phase != phase || coverAppearance != appearance
                || self.progress != progress
        else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }

        if self.pageID != pageID {
            reset()
            self.pageID = pageID
        }
        updateAppearance(appearance)
        let progressChanged = self.progress != progress
        self.progress = progress

        if self.phase != phase {
            cancelCue()
            self.phase = phase
            switch phase {
            case .idle: hideCover()
            case .waiting: waitForPaint()
            case .painted: revealPage()
            }
        }
        if phase == .waiting, showsProgress, progressChanged {
            updateProgress(animated: !appearance.reduceMotion)
        }
    }

    func setLoadingAccessibilityLabel(_ label: String?) {
        guard loadingAccessibilityLabel != label else { return }
        loadingAccessibilityLabel = label
        setAccessibilityLabel(label)
        setAccessibilityElement(label != nil)
    }

    func reset() {
        cancelCue()
        phase = .idle
        pageID = nil
        hideCover()
    }

    private func cancelCue() {
        generation &+= 1
        cueTask?.cancel()
        cueTask = nil
    }

    private func waitForPaint() {
        hideCover()
        canvasLayer.opacity = 1
        let generation = generation
        cueTask = Task { [weak self] in
            try? await Task.sleep(for: Self.cueDelay)
            guard !Task.isCancelled, let self, self.generation == generation else { return }
            self.showCue()
        }
    }

    private func showCue() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        cueTask = nil
        showsProgress = true
        updateProgress(animated: false)
        progressLayer.opacity = 1
        guard let appearance = coverAppearance, appearance.allowsDissolve,
            let texture = Self.makeShimmerTexture(appearance: appearance)
        else { return }

        shimmerLayer.contents = texture
        shimmerLayer.opacity = 1
        shimmerLayer.transform = CATransform3DMakeTranslation(1, 0, 0)
        let pass = CABasicAnimation(keyPath: "transform.translation.x")
        pass.fromValue = -2
        pass.toValue = 1
        pass.duration = Self.shimmerDuration
        pass.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        shimmerLayer.add(pass, forKey: "shimmer")
    }

    private func revealPage() {
        guard showsProgress, coverAppearance?.allowsDissolve == true else {
            hideCover()
            return
        }
        showsProgress = false
        // Freeze the pass where the ready frame caught it. Fade only the
        // cover, with the engine already showing at full opacity behind it.
        shimmerLayer.transform = shimmerLayer.presentation()?.transform ?? shimmerLayer.transform
        shimmerLayer.removeAllAnimations()
        dissolve(canvasLayer)
        dissolve(progressLayer)
    }

    private func dissolve(_ layer: CALayer) {
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = layer.opacity
        fade.toValue = 0
        fade.duration = CrestMotion.contentRevealTransition
        fade.timingFunction = CAMediaTimingFunction(name: .easeOut)
        layer.opacity = 0
        layer.add(fade, forKey: "reveal")
    }

    private func hideCover() {
        showsProgress = false
        canvasLayer.removeAllAnimations()
        canvasLayer.opacity = 0
        progressLayer.removeAllAnimations()
        progressLayer.opacity = 0
        shimmerLayer.removeAllAnimations()
        shimmerLayer.opacity = 0
    }

    private func updateAppearance(_ appearance: Appearance) {
        guard coverAppearance != appearance else { return }
        let previous = coverAppearance
        coverAppearance = appearance
        canvasLayer.backgroundColor = appearance.canvas
        progressLayer.backgroundColor = appearance.accent
        if appearance.reduceMotion { progressLayer.removeAnimation(forKey: "progress") }

        if !appearance.allowsDissolve {
            shimmerLayer.removeAllAnimations()
            shimmerLayer.opacity = 0
            canvasLayer.removeAnimation(forKey: "reveal")
            progressLayer.removeAnimation(forKey: "reveal")
        } else if shimmerLayer.opacity != 0,
            shimmerLayer.animation(forKey: "shimmer") != nil || canvasLayer.animation(forKey: "reveal") != nil,
            previous?.canvas != appearance.canvas || previous?.shimmer != appearance.shimmer
        {
            shimmerLayer.contents = Self.makeShimmerTexture(appearance: appearance)
        }
    }

    private func updateProgress(animated: Bool) {
        let previous = progressLayer.presentation()?.transform ?? progressLayer.transform
        let next = CATransform3DMakeScale(progress, 1, 1)
        progressLayer.transform = next
        guard animated else { return }
        let change = CABasicAnimation(keyPath: "transform")
        change.fromValue = NSValue(caTransform3D: previous)
        change.toValue = NSValue(caTransform3D: next)
        change.duration = CrestMotion.loadingProgressTransition
        change.timingFunction = CAMediaTimingFunction(name: .easeOut)
        progressLayer.add(change, forKey: "progress")
    }

    // MARK: - Actions - Layout

    override func layout() {
        super.layout()
        guard canvasLayer.frame != bounds else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        canvasLayer.frame = bounds
        shimmerTrack.transform = CATransform3DMakeScale(bounds.width, bounds.height, 1)
        progressLayer.bounds = CGRect(x: 0, y: 0, width: bounds.width, height: Self.progressHeight)
        CATransaction.commit()
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    private static func makeShimmerTexture(appearance: Appearance) -> CGImage? {
        let color = appearance.shimmer
        let stops: [CGFloat] = [0, 0.10, 0.50, 0.88, 1, 0.88, 0.50, 0.10, 0]
        let colors = stops.map { color.copy(alpha: color.alpha * $0) ?? color } as CFArray
        let positions: [CGFloat] = [0, 0.12, 0.28, 0.41, 0.50, 0.59, 0.72, 0.88, 1]
        guard let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: positions),
            let bitmap = CGContext(
                data: nil, width: textureWidth, height: 1, bitsPerComponent: 8, bytesPerRow: 0,
                space: colorSpace, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
            )
        else { return nil }
        // Both ends match the flat backdrop. The compositor can move the
        // opaque strip over it without blending a pane-sized translucent layer.
        bitmap.setFillColor(appearance.canvas)
        bitmap.fill(CGRect(x: 0, y: 0, width: textureWidth, height: 1))
        bitmap.drawLinearGradient(
            gradient, start: .zero, end: CGPoint(x: textureWidth, y: 0), options: [])
        return bitmap.makeImage()
    }
}
