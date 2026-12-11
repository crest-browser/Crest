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
        let lines = subtitles.lines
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
    /// band's box, its background behind the text and its text colour, each
    /// at its opacity, or white on a dark band where it gives none.
    private func styledText(_ lines: String) -> NSAttributedString {
        let domain = MACaptionAppearanceDomain.user
        let scale = MACaptionAppearanceGetRelativeCharacterSize(domain, nil)
        let size = max(Self.minimumTextSize, bounds.height * Self.relativeTextSize) * (scale > 0 ? scale : 1)
        let foreground = NSColor(cgColor: MACaptionAppearanceCopyForegroundColor(domain, nil).takeRetainedValue())
        let background = NSColor(cgColor: MACaptionAppearanceCopyBackgroundColor(domain, nil).takeRetainedValue())
        let window = NSColor(cgColor: MACaptionAppearanceCopyWindowColor(domain, nil).takeRetainedValue())
        band.layer?.backgroundColor =
            (window?.withAlphaComponent(MACaptionAppearanceGetWindowOpacity(domain, nil))
            ?? .black.withAlphaComponent(CrestOpacity.subtitleBand)).cgColor
        band.layer?.cornerRadius = MACaptionAppearanceGetWindowRoundedCornerRadius(domain, nil)
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        var attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: size),
            .foregroundColor: foreground?.withAlphaComponent(MACaptionAppearanceGetForegroundOpacity(domain, nil))
                ?? NSColor.white,
            .paragraphStyle: paragraph,
        ]
        let backgroundOpacity = MACaptionAppearanceGetBackgroundOpacity(domain, nil)
        if let background, backgroundOpacity > 0 {
            attributes[.backgroundColor] = background.withAlphaComponent(backgroundOpacity)
        }
        return NSAttributedString(string: lines, attributes: attributes)
    }

    /// Lays the band out again whenever the lines change.
    private func observeSubtitles() {
        withObservationTracking {
            _ = subtitles.lines
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.layoutBand()
                self?.observeSubtitles()
            }
        }
    }
}
