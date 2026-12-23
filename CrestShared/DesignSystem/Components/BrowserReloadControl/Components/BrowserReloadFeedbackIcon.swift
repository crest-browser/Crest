import SwiftUI

struct BrowserReloadFeedbackIcon: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let degrees: Double
    let showsStop: Bool
    let pointSize: CGFloat

    var body: some View {
        // The SF Symbol's arrowhead sits above the ring. Center the ring on
        // the pivot, then restore the symbol's original vertical alignment.
        let ringOffset = pointSize * 0.1
        ZStack {
            BrowserChromeSymbolLabel(systemName: "arrow.clockwise", pointSize: pointSize)
                .offset(y: -ringOffset)
                .rotationEffect(.degrees(degrees))
                .offset(y: ringOffset)
                .opacity(showsStop ? 0 : 1)

            BrowserChromeSymbolLabel(systemName: "xmark", pointSize: pointSize)
                .scaleEffect(showsStop ? 1 : CrestMotion.stopEntranceScale)
                .animation(
                    (showsStop ? CrestMotion.stopSettle : CrestMotion.controlState).unlessReducingMotion(reduceMotion),
                    value: showsStop
                )
                .opacity(showsStop ? 1 : 0)
                .animation(
                    (showsStop ? CrestMotion.surface : CrestMotion.controlState).unlessReducingMotion(reduceMotion),
                    value: showsStop
                )
        }
    }
}
