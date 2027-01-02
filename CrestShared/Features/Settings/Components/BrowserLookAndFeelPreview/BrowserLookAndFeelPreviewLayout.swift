import SwiftUI

/// Pins a window preview beside the settings when both fit. A narrower
/// pane draws its preview within the form column.
struct BrowserLookAndFeelPreviewLayout<Content: View>: View {
    let space: BrowserSpaceAppearance?
    var showsPreview = true
    @ViewBuilder let form: (_ inline: Bool) -> Content

    var body: some View {
        GeometryReader { geometry in
            let columns = showsPreview ? BrowserLookAndFeelColumns(width: geometry.size.width) : nil
            HStack(alignment: .top, spacing: 0) {
                if let columns {
                    BrowserLookAndFeelPreview(space: space, fillsHeight: true)
                        .frame(width: columns.preview)
                        .padding(.leading, BrowserLookAndFeelColumns.previewLeadingPadding)
                        .padding(.vertical, CrestSpacing.extraLarge)
                }
                form(showsPreview && columns == nil)
                    .frame(width: columns?.form)
            }
            .frame(width: geometry.size.width, alignment: .leading)
        }
    }
}
