import SwiftUI

/// The Extensions button: a button's cell with the puzzle piece, which opens
/// the list of every extension the shown Space has
/// (``BrowserLayoutExtensionsList``), and stays lit while it stands open.
/// Where the window's engine runs no extensions, or the shown Space is
/// locked, it does nothing.
struct BrowserLayoutExtensionsButton: View {
    // MARK: - Variables

    let context: BrowserLayoutPieceContext
    let form: BrowserLayoutPieceForm
    /// The plate the button fills.
    let plate: CGSize

    /// Where the button stands in the window, which its list grows out of.
    @State private var frame = CGRect.zero

    private var presentation: BrowserLayoutPlatePresentation { context.extensionsList }

    /// Whether the Space has extensions to list here.
    private var offers: Bool {
        guard let space = context.space, !context.isSpaceLocked else { return false }
        return BrowserEngineExtensionsList.offers(
            space, page: context.page(shownIn: space), browser: context.model.browser)
    }

    // MARK: - Actions - Presentation

    var body: some View {
        let command = BrowserCommand.listExtensions
        Button(String(localized: command.title), systemImage: command.symbol) {
            presentation.toggle(from: frame, form: form)
        }
        .labelStyle(.iconOnly)
        .font(form.isHeld ? .system(size: BrowserTabTrailingControlMetrics.pointer.glyphSize, weight: .medium) : nil)
        .foregroundStyle(form.isHeld ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary))
        .buttonStyle(CrestChromeButtonStyle(controlSize: plate, isSelected: presentation.phase.isListed))
        .help(Text(command.title))
        .disabled(!offers)
        .onGeometryChange(for: CGRect.self) {
            $0.frame(in: .global)
        } action: { frame in
            self.frame = frame
            // The list opens from the shown page's button alone.
            guard !context.isBeside else { return }
            if presentation.controlFrame.size == frame.size { presentation.controlMoved(to: frame) }
        }
    }
}
