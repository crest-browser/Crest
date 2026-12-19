import SwiftUI

struct BrowserTabSavedLocationIndicator: View {
    static let width: CGFloat = 14

    let restore: () -> Void

    var body: some View {
        Text(verbatim: "/")
            .font(.system(size: 13, weight: .medium, design: .rounded))
            .foregroundStyle(.tertiary)
            .frame(width: Self.width, height: CrestLayout.minimumHitTarget)
            .contentShape(.rect)
            #if os(iOS)
                .onTapGesture(count: 2, perform: restore)
            #endif
            .help("Away from saved location — double-click to return")
            .accessibilityElement()
            .accessibilityLabel("Away from saved location")
            .accessibilityHint("Double-click to return to the saved URL")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(named: Text("Return to Saved URL"), restore)
    }

}

#if DEBUG
    #Preview("Component") {
        BrowserTabSavedLocationIndicator(restore: {}).padding()
    }
#endif
