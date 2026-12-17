import SwiftUI

/// The pieces a person can add to the layout, as tiles: every kind the layout
/// doesn't hold yet, and the ones it may hold many of.
struct BrowserLayoutEditorGallery: View {
    // MARK: - Variables

    let session: BrowserLayoutEditorSession
    let dismiss: () -> Void

    private var kinds: [LayoutPieceKind] {
        guard let layout = session.shown else { return [] }
        let plan = BrowserLayoutPlan(editing: layout)
        return LayoutPieceKind.all.filter { $0.allowsMany || !plan.places($0) }
    }

    // MARK: - Actions - Presentation

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Add to Layout")
                .font(.headline)
            if kinds.isEmpty {
                Text("Everything is already in the layout.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(92), spacing: 8), count: 4), spacing: 8) {
                    ForEach(kinds, id: \.tag) { kind in
                        Button {
                            session.add(kind)
                            dismiss()
                        } label: {
                            VStack(spacing: 6) {
                                Image(systemName: kind.symbol)
                                    .font(.system(size: 18))
                                    .frame(height: 22)
                                Text(kind.title)
                                    .font(.caption)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(width: 92, height: 70)
                        }
                        .buttonStyle(CrestChromeButtonStyle(controlSize: nil, showsRestingFill: true))
                    }
                }
            }
        }
        .padding(14)
    }
}
