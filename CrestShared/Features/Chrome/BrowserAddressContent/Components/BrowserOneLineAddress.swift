import SwiftUI

/// The domain keeps its room as the path truncates. An editable field
/// supplies its own domain to track the transition into editing.
struct BrowserOneLineAddress<Domain: View>: View {
    // MARK: - Variables

    let presentation: BrowserAddressPresentation
    @ViewBuilder let domain: () -> Domain

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            domain().layoutPriority(1)
            if let route = presentation.route {
                Text(verbatim: route)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        }
    }
}
