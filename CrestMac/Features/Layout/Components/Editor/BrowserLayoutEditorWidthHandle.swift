import SwiftUI

/// The handle along a side's inner edge that widens it, or narrows it into a
/// rail.
struct BrowserLayoutEditorWidthHandle: View {
    // MARK: - Variables

    /// Takes how far the handle has been dragged across.
    let change: (CGFloat) -> Void
    let end: () -> Void

    @State private var isHovering = false

    // MARK: - Actions - Presentation

    var body: some View {
        Capsule()
            .fill(isHovering ? Color.accentColor : Color.secondary.opacity(0.6))
            .frame(width: 5, height: 44)
            .padding(.horizontal, 5)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .onHover { hovering in
                isHovering = hovering
                if hovering { NSCursor.resizeLeftRight.push() } else { NSCursor.pop() }
            }
            .gesture(
                DragGesture(minimumDistance: 1, coordinateSpace: .named(BrowserLayoutEditorView.space))
                    .onChanged { change($0.translation.width) }
                    .onEnded { _ in end() }
            )
            .help(Text("Drag to resize. Narrow it to make a rail."))
            .accessibilityLabel(Text("Resize"))
    }
}
