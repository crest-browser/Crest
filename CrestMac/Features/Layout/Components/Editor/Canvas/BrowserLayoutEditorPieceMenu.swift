import AppKit

/// A piece's menu in the layout editor: Grow, which fills its row or column,
/// where it may, Default Size, and Remove. Its other sizes are set in the
/// editor's settings column and by its grabbers.
@MainActor
final class BrowserLayoutEditorPieceMenu: NSMenu {
    // MARK: - Variables

    /// What each item does, by its tag.
    private var actions: [() -> Void] = []

    // MARK: - Initializers

    init(placement: BrowserLayoutEditorFrames.Placement, session: BrowserLayoutEditorSession) {
        super.init(title: "")
        let piece = placement.piece
        if piece.kind.controlUnits == nil, let span = placement.span {
            if span.grows {
                let isAcross = placement.form.isAcross
                add(
                    String(localized: "Grow"),
                    symbol: isAcross ? "arrow.left.and.right" : "arrow.up.and.down", isOn: piece.grows
                ) { session.resize(piece.sized(grows: !piece.grows)) }
            }
            if span.maximum > span.minimum || span.grows {
                add(
                    String(localized: "Default Size"), symbol: "arrow.counterclockwise", isOn: false,
                    isEnabled: piece.units != span.standard || piece.grows
                ) { session.resize(piece.sized(units: span.standard, grows: false, breadth: 0, weight: 1)) }
            }
        }
        guard !piece.kind.isRequired else { return }
        if !items.isEmpty { addItem(.separator()) }
        add(String(localized: "Remove"), symbol: "minus.circle", isOn: false) { session.remove(piece) }
    }

    @available(*, unavailable)
    required init(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Actions - Items

    @objc private func choose(_ item: NSMenuItem) {
        guard actions.indices.contains(item.tag) else { return }
        actions[item.tag]()
    }

    // MARK: - Mutators

    private func add(
        _ title: String, symbol: String, isOn: Bool, isEnabled: Bool = true, action: @escaping () -> Void
    ) {
        let item = NSMenuItem(title: title, action: isEnabled ? #selector(choose(_:)) : nil, keyEquivalent: "")
        item.target = self
        item.tag = actions.count
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        item.state = isOn ? .on : .off
        actions.append(action)
        addItem(item)
    }
}
