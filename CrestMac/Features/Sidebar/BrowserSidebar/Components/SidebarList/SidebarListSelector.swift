import AppKit
import QuartzCore
import SwiftUI

/// The selection while it moves between the native sidebar list's rows, or
/// stands at the list's edge as the pill: one surface over the rows, which
/// carries the selected row's icon and title with it. On its way to a pinned
/// tile above the list, and back, it shows over the header between them and
/// becomes the tile, or the row, as it goes.
///
/// Core Animation moves it and changes its shape. The surface and the rows it
/// carries are drawn once, at sizes that do not change, and the surface's
/// own layer clips them to the shape it has, so SwiftUI lays nothing out
/// while the selection moves or the list scrolls. All of it plays relative to
/// where the surface rests, so a list that scrolls under a move only shifts
/// that place, and the move plays on.
@MainActor
final class SidebarListSelector: NSView {
    // MARK: - Types

    private final class Part: NSView {
        override var isFlipped: Bool { true }
    }

    /// What the selection is made of over a tab: the surface under what it
    /// carries, and what that wears.
    struct Surface {
        let ground: SidebarListHostedView<SidebarListSelectorGround>
        let style: SidebarListSelectorStyle
    }

    /// A row the selection carries, as it looks in its place in the list, or a
    /// pinned tile as it looks above it.
    struct Cargo {
        let tabID: UUID
        let picture: SidebarListHostedView<SidebarListSelectorRow>
        let size: CGSize
        /// How far the row's favicon begins past its surface's leading edge.
        let lead: CGFloat
        /// The surface of the pinned tile carried, or nil for a row, which
        /// lies on the list's own.
        let tile: Surface?
    }

    /// One of the two views that draw what the selection carries, which
    /// take turns as it goes from one row to another.
    private final class Carrier {
        var host: NSHostingView<SidebarListHostedView<SidebarListSelectorRow>>?
        var tabID: UUID?
        var size = CGSize.zero
        var lead: CGFloat = 0
    }

    /// One of the surfaces the selection goes between.
    private final class Ground {
        var host: NSHostingView<SidebarListHostedView<SidebarListSelectorGround>>?
        var style: SidebarListSelectorStyle?
    }

    // MARK: - Static Variables

    /// The surface's travel, by which the selector tells how far its motion
    /// has run.
    private static let travelKey = "sidebar-list-selection-travel"
    /// How far the drawn surface stands out past the list, so its own edges
    /// never show.
    private static let groundOutset: CGFloat = 24
    /// The soft end of what shows of the row, past the favicon once the
    /// selection is the pill.
    private static let fadeWidth: CGFloat = 16
    /// How much of the way into the pill a press finds it.
    private static let pressableCollapse: CGFloat = 0.5

    // MARK: - Variables

    /// The list under the selector, which scrolling over the pill moves.
    weak var scrollView: NSScrollView?
    /// Told when the selection comes to rest after a move.
    var didArrive: (() -> Void)?

    /// What the surface casts round it. It travels with the surface, and is as
    /// large as the list whatever the surface's size.
    private let halo = Part()
    private let shadowLayer = CALayer()
    private let glowLayer = CALayer()
    private let glowMask = CAShapeLayer()
    private let body = Part()
    /// The surface of the list's rows, then two of pinned tiles, which take
    /// turns as the selection goes from one tile to another.
    private let grounds = [Ground(), Ground(), Ground()]
    /// Which of `grounds` the selection lies on where it comes to rest.
    private var ground = 0
    private let cargo = Part()
    private let cargoMask = CAGradientLayer()
    private var press: NSHostingView<SidebarListHostedView<SidebarListSelectorPress>>?

    private var carriers = [Carrier(), Carrier()]
    private var pill = SidebarListSelectorPose.Pill(iconSize: TabFaviconMetrics.defaultSize)
    private var isRightToLeft = false

    /// The selection's motion, on a clock of its own that runs only while
    /// the motion plays, or nil while the selector is away.
    private var motion: SidebarListSelectorMotion?
    /// When on that clock the motion that plays began, and ends.
    private var playing: (start: TimeInterval, end: TimeInterval) = (0, 0)
    private var generation = 0
    /// Whether the selector shows: one that waits for the row to give the
    /// selection up, or that has given it back, is laid out unseen.
    private var isShown = false
    /// Whether the pill takes presses.
    var takesPresses = true

    override var isFlipped: Bool { true }

    /// Whether the selector holds the selection, rather than a row.
    var isOut: Bool { motion != nil }
    var isMoving: Bool { motion?.settlesAt.map { $0 > time } ?? false }
    /// Where the selection is going, or stands.
    var resting: SidebarListSelectorPose? { motion?.resting }

    /// How much of the selection each of `grounds` is where it rests.
    private var restingShares: [CGFloat] {
        motion?.shares(at: .infinity) ?? grounds.indices.map { $0 == ground ? 1 : 0 }
    }

    private var isPressable: Bool {
        isShown && takesPresses && (resting?.collapse ?? 0) >= Self.pressableCollapse
    }

    /// The time on the motion's clock.
    var time: TimeInterval {
        guard let elapsed = BrowserStagePiece.elapsed(Self.travelKey, on: body.layer, at: CACurrentMediaTime()) else {
            return playing.end
        }
        return min(playing.end, playing.start + elapsed)
    }

    private var frameStep: TimeInterval { BrowserStagePiece.frameStep(on: window?.screen) }

    // MARK: - Initializers

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        clipsToBounds = true
        isHidden = true
        for part in [halo, body, cargo] { part.wantsLayer = true }
        addSubview(halo)
        for layer in [shadowLayer, glowLayer] { halo.layer?.addSublayer(layer) }
        glowMask.fillRule = .evenOdd
        glowLayer.mask = glowMask
        body.clipsToBounds = true
        body.layer?.cornerCurve = .continuous
        addSubview(body)
        body.addSubview(cargo)
        cargoMask.colors = [NSColor.black.cgColor, NSColor.black.cgColor, NSColor.clear.cgColor]
        cargo.layer?.mask = cargoMask
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Actions - Input

    /// Only the pill takes presses. Over a row, the row answers, as it does
    /// while it draws the selection itself.
    override func hitTest(_ point: NSPoint) -> NSView? {
        guard isPressable, let press, let hit = super.hitTest(point), hit.isDescendant(of: press) else { return nil }
        return hit
    }

    override func scrollWheel(with event: NSEvent) {
        guard let scrollView else { return super.scrollWheel(with: event) }
        scrollView.scrollWheel(with: event)
    }

    override func accessibilityChildren() -> [Any]? {
        isPressable ? press.map { [$0] } ?? [] : []
    }

    // MARK: - Actions - Drawing

    /// Draws the selection's surface over the list's rows and what it wears.
    func draw(_ surface: Surface, pill: SidebarListSelectorPose.Pill) {
        let style = surface.style
        isRightToLeft = surface.ground.environment.layoutDirection == .rightToLeft
        self.pill = pill
        draw(surface, at: 0)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for (layer, worn) in [(shadowLayer, style.shadow), (glowLayer, style.glow)] {
            layer.isHidden = worn == nil
            guard let worn else { continue }
            layer.shadowColor = worn.color.cgColor
            layer.shadowOpacity = 1
            layer.shadowRadius = worn.radius
            layer.shadowOffset = CGSize(width: 0, height: worn.yOffset * Self.direction(in: halo))
        }
        wear(restingShares)
        CATransaction.commit()
    }

    /// Draws `surface` as the one at `index` among `grounds`.
    private func draw(_ surface: Surface, at index: Int) {
        let ground = grounds[index]
        ground.style = surface.style
        if let host = ground.host {
            host.rootView = surface.ground
        } else {
            let host = Self.host(surface.ground)
            body.addSubview(host, positioned: .below, relativeTo: cargo)
            ground.host = host
        }
    }

    /// Lays the selection on the surface of `tile` from its next move on, or
    /// on the list's own for nil. A tile it `exchanges` for another is drawn
    /// on the surface that shows less, and fades in over the one it leaves.
    private func stand(on tile: Surface?, exchanges: Bool) {
        guard let tile else {
            ground = 0
            return
        }
        if exchanges || ground == 0 {
            let shares = motion?.shares(at: time) ?? grounds.map { _ in 0 }
            let tiles = grounds.indices.dropFirst()
            ground =
                tiles.first { grounds[$0].style == tile.style } ?? tiles.min { shares[$0] < shares[$1] } ?? 0
        }
        draw(tile, at: ground)
    }

    /// Shows each of `grounds`, and wears its edge and glow, by its share.
    private func wear(_ shares: [CGFloat]) {
        for (ground, share) in zip(grounds, shares) { ground.host?.layer?.opacity = Self.opacity(ofGround: share) }
        guard let style = style(at: shares) else { return }
        body.layer?.borderColor = style.edge.cgColor
        body.layer?.borderWidth = style.edge.opacity > 0 ? style.edgeWidth : 0
        if let glow = style.glow { glowLayer.shadowColor = glow.color.cgColor }
    }

    /// What the selection wears while each of `grounds` is as much of it as
    /// its share, or nil before any is drawn.
    private func style(at shares: [CGFloat]) -> SidebarListSelectorStyle? {
        let worn = zip(grounds, shares).compactMap { ground, share in
            share > 0 ? ground.style.map { (style: $0, share: share) } : nil
        }
        return worn.count > 1 ? SidebarListSelectorStyle(blending: worn) : worn.first?.style
    }

    /// A surface shows whole until the one that takes its place does, so the
    /// rows never show through between them.
    private static func opacity(ofGround share: CGFloat) -> Float { Float(min(1, share * 2)) }

    /// Draws what the pill answers: its arrow, toward the row past an edge.
    func draw(press view: SidebarListHostedView<SidebarListSelectorPress>) {
        if let press {
            press.rootView = view
        } else {
            let host = Self.host(view)
            body.addSubview(host, positioned: .above, relativeTo: cargo)
            press = host
        }
    }

    /// Carries `row` from now on. While the selection shows and `exchanges`,
    /// the row it carried gives way to this one on the way.
    func carry(_ row: Cargo, exchanges: Bool) {
        if carriers[0].tabID != row.tabID, carriers[0].tabID != nil {
            // Midway through an exchange the row that shows more stays.
            if !exchanges || (motion?.exchanged(at: time) ?? 1) >= 0.5 { carriers.swapAt(0, 1) }
            if exchanges { motion?.exchange(at: time, along: CrestMotion.selectionGlideSpring) }
        }
        let carrier = carriers[0]
        carrier.tabID = row.tabID
        carrier.size = row.size
        carrier.lead = row.lead
        if let host = carrier.host {
            host.rootView = row.picture
        } else {
            let host = Self.host(row.picture)
            cargo.addSubview(host)
            carrier.host = host
        }
        stand(on: row.tile, exchanges: exchanges)
    }

    /// Draws the carried row at `size`, its favicon `lead` in, as the list
    /// gives its place.
    func fit(_ size: CGSize, lead: CGFloat) {
        carriers[0].size = size
        carriers[0].lead = lead
    }

    private static func host<Content: View>(_ view: Content) -> NSHostingView<Content> {
        let host = NSHostingView(rootView: view)
        host.sizingOptions = []
        host.safeAreaRegions = []
        host.wantsLayer = true
        return host
    }

    // MARK: - Actions - Moving

    /// Stands the selection at `pose` at once.
    func place(at pose: SidebarListSelectorPose) {
        motion = SidebarListSelectorMotion(at: pose, on: ground, of: grounds.count)
        playing = (0, 0)
        render()
    }

    /// Sends the selection to `pose` from where it shows, keeping its speed.
    func move(to pose: SidebarListSelectorPose) {
        guard motion != nil else { return place(at: pose) }
        motion?.move(to: pose, on: ground, at: time, along: CrestMotion.selectionGlideSpring)
        render()
    }

    /// Moves the selection, and where it is headed, by `distance` down, with
    /// the rows under it. What plays goes on undisturbed, as it is relative
    /// to where the surface rests.
    func shift(by distance: CGFloat) {
        motion?.shift(by: distance)
        guard let origin = resting?.frame.origin else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for part in [halo, body] { part.setFrameOrigin(origin) }
        CATransaction.commit()
    }

    /// Shows the selection where it is.
    func reveal() {
        guard motion != nil, !isShown else { return }
        isShown = true
        setOpacity(1)
    }

    /// Lets the selection go to a row, or away, at once on screen. The view
    /// hides in the next turn, as this one may be in the middle of drawing
    /// the row that takes the selection.
    func withdraw() {
        guard motion != nil else { return }
        motion = nil
        isShown = false
        generation += 1
        setOpacity(0)
        DispatchQueue.main.async { [weak self] in
            guard let self, motion == nil else { return }
            stopPlaying()
            isHidden = true
        }
    }

    /// Shows the selector at `opacity` from the frame being drawn, whatever
    /// animation the update it happens in runs with.
    private func setOpacity(_ opacity: CGFloat) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer?.removeAnimation(forKey: "opacity")
        layer?.opacity = Float(opacity)
        CATransaction.commit()
    }

    private func stopPlaying() {
        let carried = carriers.compactMap(\.host)
        let layers =
            [layer, halo.layer, shadowLayer, glowLayer, glowMask, cargoMask, body.layer, press?.layer]
            + carried.map(\.layer) + grounds.map { $0.host?.layer }
        for layer in layers { layer?.removeAllAnimations() }
    }

    /// Lays the selection where its motion settles, and plays the way there
    /// from where it shows now.
    private func render() {
        guard let motion else { return }
        let start = time
        let end = max(start, motion.settlesAt ?? start)
        generation += 1
        let current = generation
        isHidden = false
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        // The list's edges cut the selection off over its rows. On its way to
        // a pinned tile and back it shows over the header between them.
        let reachesTile = ground != 0 || motion.changesSurface
        if reachesTile || !clipsToBounds { wear(restingShares) }
        clipsToBounds = !reachesTile || (motion.resting.collapse == 1 && motion.resting.frame.maxY <= 0)
        lay(at: motion.resting, exchanged: motion.exchanged(at: .infinity))
        CATransaction.commit()
        stopPlaying()
        playing = (start, end)
        guard end > start, window != nil else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        CATransaction.setCompletionBlock { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.generation == current else { return }
                self.clipsToBounds = self.ground == 0
                self.didArrive?()
            }
        }
        play(motion, from: start, lasting: end - start)
        CATransaction.commit()
    }

    /// Lays every part out as `pose` shows it.
    private func lay(at pose: SidebarListSelectorPose, exchanged: CGFloat) {
        layer?.opacity = isShown ? 1 : 0
        body.frame = pose.frame
        body.layer?.cornerRadius = pose.cornerRadius
        let outset = Self.groundOutset
        // Either end of a move may be the taller, as a pinned tile is.
        let tallest = carriers.map(\.size.height).reduce(pose.frame.height, max)
        let room = CGRect(x: 0, y: 0, width: bounds.width, height: tallest * 2)
        let groundFrame = room.insetBy(dx: -outset, dy: -outset)
        for host in grounds.compactMap(\.host) where host.frame != groundFrame { host.frame = groundFrame }
        if cargo.frame != room { cargo.frame = room }
        for (index, carrier) in carriers.enumerated() {
            guard let host = carrier.host else { continue }
            host.frame = CGRect(origin: origin(of: carrier, in: pose), size: carrier.size)
            host.layer?.opacity = Self.opacity(ofCarrier: index, exchanged: exchanged)
        }
        press?.frame = CGRect(origin: pressOrigin(in: pose), size: pill.size)
        press?.layer?.opacity = Self.pressOpacity(in: pose)
        layCargoMask(at: pose)
        halo.frame = CGRect(origin: pose.frame.origin, size: bounds.size)
        let haloBounds = halo.layer?.bounds ?? .zero
        for layer in [shadowLayer, glowLayer, glowMask] { layer.frame = haloBounds }
        shadowLayer.shadowPath = haloPath(around: pose)
        glowLayer.shadowPath = shadowLayer.shadowPath
        glowMask.path = glowMaskPath(around: pose)
    }

    /// Plays `motion` from `start` on its clock, a sample for each frame.
    private func play(_ motion: SidebarListSelectorMotion, from start: TimeInterval, lasting duration: TimeInterval) {
        guard let bodyLayer = body.layer else { return }
        let step = frameStep
        let count = max(1, Int((duration / step).rounded(.up)))
        let times = (0...count).map { start + min(duration, Double($0) * step) }
        let poses = times.map { motion.pose(at: $0) }
        let rest = motion.resting
        func add(
            _ keyPath: String, to layer: CALayer?, key: String? = nil, isAdditive: Bool = false,
            value: (_ index: Int) -> Any
        ) {
            guard let layer else { return }
            let animation = BrowserStagePiece.motion(keyPath, on: layer, lasting: duration, step: step) { time in
                value(min(count, Int((time / step - 0.001).rounded(.up))))
            }
            animation.isAdditive = isAdditive
            layer.add(animation, forKey: key ?? keyPath)
        }
        func glide(_ layer: CALayer?, in parent: NSView, to end: CGPoint, key: String, at point: (Int) -> CGPoint) {
            let direction = Self.direction(in: parent)
            add("position", to: layer, key: key, isAdditive: true) { index in
                let shown = point(index)
                return NSValue(point: CGPoint(x: shown.x - end.x, y: (shown.y - end.y) * direction))
            }
        }
        for layer in [halo.layer, bodyLayer] {
            glide(layer, in: self, to: rest.frame.origin, key: Self.travelKey) { poses[$0].frame.origin }
        }
        if poses.contains(where: { $0.frame.size != rest.frame.size || $0.cornerRadius != rest.cornerRadius }) {
            add("bounds.size.width", to: bodyLayer, isAdditive: true) {
                NSNumber(value: Double(poses[$0].frame.width - rest.frame.width))
            }
            add("bounds.size.height", to: bodyLayer, isAdditive: true) {
                NSNumber(value: Double(poses[$0].frame.height - rest.frame.height))
            }
            add("cornerRadius", to: bodyLayer) { NSNumber(value: Double(poses[$0].cornerRadius)) }
            if grounds[0].style?.shadow != nil { add("shadowPath", to: shadowLayer) { haloPath(around: poses[$0]) } }
            if grounds[0].style?.glow != nil {
                add("shadowPath", to: glowLayer) { haloPath(around: poses[$0]) }
                add("path", to: glowMask) { glowMaskPath(around: poses[$0]) }
            }
        }
        if motion.changesSurface {
            let shares = times.map { motion.shares(at: $0) }
            for (index, ground) in grounds.enumerated() {
                add("opacity", to: ground.host?.layer) {
                    NSNumber(value: Self.opacity(ofGround: shares[$0][index]))
                }
            }
            let styles = shares.compactMap { style(at: $0) }
            if styles.count == shares.count {
                add("borderColor", to: bodyLayer) { styles[$0].edge.cgColor }
                add("borderWidth", to: bodyLayer) { NSNumber(value: Double(styles[$0].edgeWidth)) }
                if grounds[0].style?.glow != nil {
                    add("shadowColor", to: glowLayer) { (styles[$0].glow?.color ?? styles[$0].edge).cgColor }
                }
            }
        }
        let exchanges = times.map { motion.exchanged(at: $0) }
        for (index, carrier) in carriers.enumerated() {
            guard let host = carrier.host else { continue }
            glide(host.layer, in: cargo, to: origin(of: carrier, in: rest), key: "position") {
                origin(of: carrier, in: poses[$0])
            }
            guard exchanges.contains(where: { $0 < 1 }) else { continue }
            add("opacity", to: host.layer) { NSNumber(value: Self.opacity(ofCarrier: index, exchanged: exchanges[$0])) }
        }
        if let press {
            glide(press.layer, in: body, to: pressOrigin(in: rest), key: "position") { pressOrigin(in: poses[$0]) }
            add("opacity", to: press.layer) { NSNumber(value: Self.pressOpacity(in: poses[$0])) }
        }
        add("position.x", to: cargoMask) { NSNumber(value: Double(cargoMaskPosition(in: poses[$0]))) }
    }

    // MARK: - Actions - Geometry

    /// Which way a layer's y runs in `view` against the view's own.
    private static func direction(in view: NSView) -> CGFloat {
        view.convertToLayer(NSPoint(x: 0, y: 1)).y - view.convertToLayer(.zero).y
    }

    /// Where something `width` wide that begins `lead` past the surface's
    /// leading edge lies in the surface.
    private func x(ofLead lead: CGFloat, width: CGFloat, in pose: SidebarListSelectorPose) -> CGFloat {
        isRightToLeft ? pose.frame.width - lead - width : lead
    }

    /// Where a carried row lies in the surface: its favicon where the
    /// surface's favicon is, and its middle at the surface's.
    private func origin(of carrier: Carrier, in pose: SidebarListSelectorPose) -> CGPoint {
        CGPoint(
            x: x(ofLead: pose.lead - carrier.lead, width: carrier.size.width, in: pose),
            y: (pose.frame.height - carrier.size.height) / 2)
    }

    private func pressOrigin(in pose: SidebarListSelectorPose) -> CGPoint {
        CGPoint(
            x: x(ofLead: pose.lead - pill.inset, width: pill.size.width, in: pose),
            y: (pose.frame.height - pill.size.height) / 2)
    }

    /// The row given way to fades in as the one before it fades out.
    private static func opacity(ofCarrier index: Int, exchanged: CGFloat) -> Float {
        Float(index == 0 ? min(1, max(0, (exchanged - 0.2) / 0.6)) : min(1, max(0, 1 - exchanged / 0.6)))
    }

    /// The arrow comes in over the last half of the way into the pill, once
    /// the title has left it room.
    private static func pressOpacity(in pose: SidebarListSelectorPose) -> Float {
        Float(min(1, max(0, (pose.collapse - pressableCollapse) / (1 - pressableCollapse))))
    }

    /// Lays the mask that shows all of a row's content over the row, and
    /// only its favicon in the pill.
    private func layCargoMask(at pose: SidebarListSelectorPose) {
        let width = cargo.bounds.width + Self.fadeWidth * 2
        let solid = NSNumber(value: Double(1 - Self.fadeWidth / max(width, 1)))
        cargoMask.locations = [0, solid, 1]
        cargoMask.startPoint = CGPoint(x: isRightToLeft ? 1 : 0, y: 0.5)
        cargoMask.endPoint = CGPoint(x: isRightToLeft ? 0 : 1, y: 0.5)
        cargoMask.anchorPoint = .zero
        cargoMask.bounds = CGRect(x: 0, y: 0, width: width, height: cargo.bounds.height)
        cargoMask.position = CGPoint(x: cargoMaskPosition(in: pose), y: 0)
    }

    private func cargoMaskPosition(in pose: SidebarListSelectorPose) -> CGFloat {
        let width = cargo.bounds.width + Self.fadeWidth * 2
        // Where the row's content has faded out, past the leading edge.
        let wide = pose.frame.width + Self.fadeWidth
        let narrow = pose.lead + pill.iconSize + Self.fadeWidth / 2
        // The title leaves ahead of the arrow, which comes over the last half.
        let share = min(1, pose.collapse / Self.pressableCollapse)
        let end = wide + (narrow - wide) * (share * share * (3 - 2 * share))
        return isRightToLeft ? pose.frame.width - end : end - width
    }

    /// The surface's outline in the halo, which begins where the surface does.
    private func haloPath(around pose: SidebarListSelectorPose) -> CGPath {
        let radius = min(pose.cornerRadius, pose.frame.width / 2, pose.frame.height / 2)
        return CGPath(
            roundedRect: halo.convertToLayer(CGRect(origin: .zero, size: pose.frame.size)), cornerWidth: radius,
            cornerHeight: radius, transform: nil)
    }

    /// All round the surface but not under it, where a glow would show
    /// through the paper.
    private func glowMaskPath(around pose: SidebarListSelectorPose) -> CGPath {
        let path = CGMutablePath()
        let outset = BrowserTabSelectionGlow.outset
        path.addRect(
            halo.convertToLayer(CGRect(origin: .zero, size: pose.frame.size).insetBy(dx: -outset, dy: -outset)))
        path.addPath(haloPath(around: pose))
        return path
    }
}

/// A row the selection carries, at the corners and indent its place in the
/// list gives it, or a pinned tile with the colors it last drew with. A tile
/// shows its icon alone, as it lies on the selection.
struct SidebarListSelectorRow: View {
    // MARK: - Variables

    let lead: SidebarListLead
    let context: BrowserSidebarListContext
    let tileColors: BrowserSidebarSelectionStage.TileColors?

    var body: some View {
        if lead.isPin {
            // A reused carrier must not keep the previous favicon's palette.
            tile.id(lead.id)
        } else {
            BrowserSidebarTabRowPicture(tab: lead.tab, context: context, isSplitGroupMember: lead.isSplitMember)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .environment(\.sidebarLayerDepth, lead.layerDepth)
                .environment(\.sidebarRowContentIndent, lead.contentIndent)
        }
    }

    private var tile: some View {
        let statusSource = BrowserTabStatusSource(tabID: lead.id, context: context, canAct: { false })
        return PinnedTabSelectionButton(
            tab: lead.tab, favicons: context.favicons, profileID: context.profileID, isSelected: true,
            isLoaded: context.isLoaded(lead.id), siteTheme: tileColors?.siteTheme, select: {},
            branding: context.space.settings.look, statusSource: statusSource,
            iconCustomization: BrowserIconCustomizationPresentation(
                isPresented: .constant(false), title: "Tab Icon", currentEmoji: nil, setEmoji: { _ in }),
            knownPalette: tileColors?.palette
        )
        .modifier(BrowserTabStatusBadgeHost(tab: statusSource, anchor: .tile))
        .modifier(SurfaceToneAppearance())
        .environment(\.browserInteractionCapabilities, context.capabilities)
        .environment(\.browserSidebarRowLook, .ink)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
