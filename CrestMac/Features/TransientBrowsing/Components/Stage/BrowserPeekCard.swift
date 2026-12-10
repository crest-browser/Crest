import SwiftUI

/// A Peek's card and its controls on the Peek's stage, laid out as SwiftUI
/// lays them out and carried along their motion by Core Animation.
struct BrowserPeekCard: NSViewRepresentable {
    let stage: BrowserPeekStage
    let content: AnyView
    let motion: BrowserTransientStage.CardMotion

    func makeNSView(context: Context) -> BrowserPeekCardView {
        let view = BrowserPeekCardView()
        view.stage = stage
        stage.card = view
        return view
    }

    func updateNSView(_ view: BrowserPeekCardView, context: Context) {
        view.stage = stage
        stage.card = view
        view.show(content, moving: motion)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: BrowserPeekCardView, context: Context) -> CGSize? {
        nsView.sizeThatFits(proposal)
    }
}
