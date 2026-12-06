import SwiftUI

/// Why a utility list is empty, as the core says: nothing listed yet, a
/// filter that leaves nothing, or a search that matches nothing.
struct BrowserUtilityListEmptyState: View {
    let empty: UtilityListEmpty
    let dismiss: (() -> Void)?

    var body: some View {
        ContentUnavailableView {
            Label {
                Text(empty.title).font(CrestTypography.displayPage)
            } icon: {
                Image(systemName: empty.symbol)
            }
        } description: {
            Text(empty.description)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        .contentShape(.rect)
        .onTapGesture {
            dismiss?()
        }
    }
}
