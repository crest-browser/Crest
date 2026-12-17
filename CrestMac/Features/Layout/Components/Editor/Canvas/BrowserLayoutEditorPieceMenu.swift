import AppKit

/// A piece's menu in the layout editor: the sizes it takes where it stands,
/// filling its row or column where it may, and Remove.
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
            if span.maximum > span.minimum {
                for units in span.minimum...span.maximum {
                    add(
                        String(localized: "Size \(units)"), symbol: "square.resize",
                        isOn: piece.units == units && !piece.grows
                    ) { session.resize(piece, units: units, grows: false) }
                }
            }
            if span.grows {
                let isAcross = placement.form.isAcross
                add(
                    isAcross ? String(localized: "Fill Row") : String(localized: "Fill Column"),
                    symbol: isAcross ? "arrow.left.and.right" : "arrow.up.and.down", isOn: piece.grows
                ) { session.resize(piece, units: piece.units, grows: !piece.grows) }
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

    private func add(_ title: String, symbol: String, isOn: Bool, action: @escaping () -> Void) {
        let item = NSMenuItem(title: title, action: #selector(choose(_:)), keyEquivalent: "")
        item.target = self
        item.tag = actions.count
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        item.state = isOn ? .on : .off
        actions.append(action)
        addItem(item)
    }
}
