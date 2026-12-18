import AppKit
import MediaAccessibility
import Observation

/// Draws the floated video's Page Subtitles as Crest's Chromium player draws
/// Text-Track Subtitles: centred near the video's bottom, in the caption
/// style the person chose in Accessibility settings, at a size that follows
/// the video's. The view covers the video and never takes the pointer.
@MainActor
final class BrowserPictureInPictureSubtitleView: NSView {
    // MARK: - Static Variables

    /// The text's size as a share of the video's height, and the least it
    /// takes, before the caption style's own scale.
    private static let relativeTextSize: CGFloat = 0.055
    private static let minimumTextSize: CGFloat = 12
    /// How far above the video's bottom the band sits, as a share of the
    /// video's height.
    private static let relativeBottomInset: CGFloat = 0.09
    /// The widest and tallest the band grows, as shares of the video's size.
    private static let relativeMaximumWidth: CGFloat = 0.9
    private static let relativeMaximumHeight: CGFloat = 0.65

    // MARK: - Types

    /// The text colour and opacity of the person's caption style, and whether
    /// a page's own colour and opacity win over each, as WebKit decides it:
    /// the style wins only where it says to use its value and the person
    /// customized it.
    private struct Foreground {
        // MARK: - Variables

        /// The style's text colour, if it gives one, and its opacity.
        let color: NSColor?
        let opacity: CGFloat
        let contentColorWins: Bool
        let contentOpacityWins: Bool

        // MARK: - Initializers

        init(
            color: NSColor?, opacity: CGFloat, colorBehavior: MACaptionAppearanceBehavior,
            opacityBehavior: MACaptionAppearanceBehavior, isCustomized: Bool
        ) {
            self.color = color
            self.opacity = opacity
            contentColorWins = Self.contentWins(colorBehavior, isCustomized: isCustomized)
            contentOpacityWins = Self.contentWins(opacityBehavior, isCustomized: isCustomized)
        }

        // MARK: - Actions - Caption Style

        /// The person's caption style for `domain` as it stands now.
        static func current(in domain: MACaptionAppearanceDomain) -> Foreground {
            var colorBehavior = MACaptionAppearanceBehavior.useContentIfAvailable
            var opacityBehavior = MACaptionAppearanceBehavior.useContentIfAvailable
            let color = NSColor(
                cgColor: MACaptionAppearanceCopyForegroundColor(domain, &colorBehavior).takeRetainedValue())
            let opacity = MACaptionAppearanceGetForegroundOpacity(domain, &opacityBehavior)
            return Foreground(
                color: color, opacity: opacity, colorBehavior: colorBehavior, opacityBehavior: opacityBehavior,
                isCustomized: MACaptionAppearanceIsCustomized(domain))
        }

        // MARK: - Actions - Colour

        /// Whether a page's value wins over a style property that behaves as
        /// `behavior`.
        private static func contentWins(_ behavior: MACaptionAppearanceBehavior, isCustomized: Bool) -> Bool {
            !(behavior == .useValue && isCustomized)
        }

        /// The colour a run in `content` is drawn in: the page's colour and
        /// alpha where each wins, the style's otherwise, or the style's alone
        /// when the page gives none. A style with no colour draws white.
        func color(for content: BrowserPageSubtitleText.Color?) -> NSColor {
            guard let content else { return (color ?? .white).withAlphaComponent(opacity) }
            let page = NSColor(
                srgbRed: CGFloat(content.red) / 255, green: CGFloat(content.green) / 255,
                blue: CGFloat(content.blue) / 255, alpha: 1)
            let base = contentColorWins ? page : color ?? .white
            return base.withAlphaComponent(contentOpacityWins ? content.alpha : opacity)
        }
    }

    /// The band: the caption style's window as its box, and the lines drawn
    /// once inside its padding, each run on the style's text background.
    /// A text field would paint translucent colours twice and fill its whole
    /// frame with the text background, so the band draws the text itself.
    private final class Band: NSView {
        // MARK: - Static Variables

        /// How the band both measures and draws its text. Measuring with the
        /// same options as drawing keeps room for the ellipsis on a cut-off
        /// last line.
        private static let drawingOptions: NSString.DrawingOptions = [
            .usesLineFragmentOrigin, .truncatesLastVisibleLine,
        ]

        // MARK: - Variables

        /// The room the band keeps round its text on each side.
        let padding: CGSize
        var text = NSAttributedString() {
            didSet {
                needsDisplay = true
                setAccessibilityValue(text.string)
            }
        }

        override var isFlipped: Bool { true }

        // MARK: - Initializers

        init(padding: CGSize) {
            self.padding = padding
            super.init(frame: .zero)
            wantsLayer = true
            layer?.masksToBounds = true
            setAccessibilityElement(true)
            setAccessibilityRole(.staticText)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            preconditionFailure("The Picture in Picture subtitles are built in code.")
        }

        // MARK: - Actions - Layout

        /// The band's size for its text when it may take up to `available`,
        /// with the padding even on every side.
        func size(within available: CGSize) -> CGSize {
            let room = CGSize(
                width: max(0, available.width - padding.width * 2),
                height: max(0, available.height - padding.height * 2))
            let fit = text.boundingRect(with: room, options: Self.drawingOptions)
            return CGSize(
                width: min(available.width, ceil(fit.width) + padding.width * 2),
                height: min(available.height, ceil(fit.height) + padding.height * 2))
        }

        // MARK: - Actions - Drawing

        override func draw(_ dirtyRect: NSRect) {
            let rect = bounds.insetBy(dx: padding.width, dy: padding.height)
            guard !rect.isEmpty else { return }
            text.draw(with: rect, options: Self.drawingOptions)
        }
    }

    // MARK: - Variables

    private let subtitles: BrowserPictureInPictureSubtitles
    private let band = Band(padding: CGSize(width: CrestSpacing.small, height: CrestSpacing.extraSmall))
    /// The least height above the video's bottom the band keeps, clear of
    /// the controls shown over it.
    private var floor: CGFloat = 0

    // MARK: - Initializers

    init(subtitles: BrowserPictureInPictureSubtitles) {
        self.subtitles = subtitles
        super.init(frame: .zero)
        band.isHidden = true
        addSubview(band)
        observeSubtitles()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        preconditionFailure("The Picture in Picture subtitles are built in code.")
    }

    // MARK: - Actions - Pointer

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    // MARK: - Actions - Layout

    /// Places the band over the video this view covers, its bottom at least
    /// `floor` above the video's, moving it in the current animation context
    /// when `animated`.
    func place(above floor: CGFloat, animated: Bool = false) {
        self.floor = floor
        layoutBand(animated: animated)
    }

    private func layoutBand(animated: Bool = false) {
        let lines = subtitles.text
        // A band that was hidden appears in place rather than sliding in
        // from where it last stood.
        let wasHidden = band.isHidden
        band.isHidden = lines.isEmpty || bounds.isEmpty
        guard !band.isHidden else { return }
        let text = styledText(lines)
        if band.text != text { band.text = text }
        let available = CGSize(
            width: bounds.width * Self.relativeMaximumWidth, height: bounds.height * Self.relativeMaximumHeight)
        let size = band.size(within: available)
        let bottom = min(max(bounds.height * Self.relativeBottomInset, floor), max(0, bounds.height - size.height))
        let frame = CGRect(x: (bounds.width - size.width) / 2, y: bottom, width: size.width, height: size.height)
            .integral
        guard band.frame != frame else { return }
        if animated, !wasHidden { band.animator().frame = frame } else { band.frame = frame }
    }

    /// Takes the person's caption style: its text scale, its window as the
    /// band's box and its background behind the text, each at its opacity,
    /// or a dark band where it gives none. Each run keeps the page's italic,
    /// bold and underline, and its colour where `Foreground` lets it win.
    private func styledText(_ lines: BrowserPageSubtitleText) -> NSAttributedString {
        let domain = MACaptionAppearanceDomain.user
        let scale = MACaptionAppearanceGetRelativeCharacterSize(domain, nil)
        let size = max(Self.minimumTextSize, bounds.height * Self.relativeTextSize) * (scale > 0 ? scale : 1)
        let foreground = Foreground.current(in: domain)
        let background = NSColor(cgColor: MACaptionAppearanceCopyBackgroundColor(domain, nil).takeRetainedValue())
        let window = NSColor(cgColor: MACaptionAppearanceCopyWindowColor(domain, nil).takeRetainedValue())
        band.layer?.backgroundColor =
            (window?.withAlphaComponent(MACaptionAppearanceGetWindowOpacity(domain, nil))
            ?? .black.withAlphaComponent(CrestOpacity.subtitleBand)).cgColor
        band.layer?.cornerRadius = MACaptionAppearanceGetWindowRoundedCornerRadius(domain, nil)
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        let font = NSFont.systemFont(ofSize: size)
        var attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: foreground.color(for: nil),
            .paragraphStyle: paragraph,
        ]
        let backgroundOpacity = MACaptionAppearanceGetBackgroundOpacity(domain, nil)
        if let background, backgroundOpacity > 0 {
            attributes[.backgroundColor] = background.withAlphaComponent(backgroundOpacity)
        }
        let text = NSMutableAttributedString()
        for (index, line) in lines.lines.enumerated() {
            if index > 0 { text.append(NSAttributedString(string: "\n", attributes: attributes)) }
            for run in line {
                var runAttributes = attributes
                runAttributes[.font] = Self.font(font, for: run)
                runAttributes[.foregroundColor] = foreground.color(for: run.color)
                if run.underline { runAttributes[.underlineStyle] = NSUnderlineStyle.single.rawValue }
                text.append(NSAttributedString(string: run.text, attributes: runAttributes))
            }
        }
        return text
    }

    /// `font` with the italic and bold `run` asks for.
    private static func font(_ font: NSFont, for run: BrowserPageSubtitleText.Run) -> NSFont {
        var traits: NSFontDescriptor.SymbolicTraits = []
        if run.italic { traits.insert(.italic) }
        if run.bold { traits.insert(.bold) }
        guard !traits.isEmpty else { return font }
        return NSFont(descriptor: font.fontDescriptor.withSymbolicTraits(traits), size: font.pointSize) ?? font
    }

    /// Lays the band out again whenever the lines change.
    private func observeSubtitles() {
        withObservationTracking {
            _ = subtitles.text
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.layoutBand()
                self?.observeSubtitles()
            }
        }
    }
}
