import SwiftUI

struct BrowserCommandPaletteResultRows: View {
    let model: BrowserCommandPaletteModel
    let group: PaletteRankedGroup
    /// The rows run from the bottom, the first nearest the field below.
    var listsUpward = false

    var body: some View {
        let selectedIndex = model.selectedResultIndex
        let selectedOpening = model.selectedOpening
        ForEach(listsUpward ? group.rows.reversed() : group.rows) { item in
            let isSelected = selectedIndex == item.index
            let opening = isSelected ? selectedOpening : .here
            if item.isProminent {
                BrowserCommandPaletteIntentRow(
                    model: model, item: item, isSelected: isSelected, selectedOpening: opening
                )
                .equatable()
                .id(item.id)
            } else {
                BrowserCommandPaletteResultRow(
                    model: model,
                    item: item,
                    isSelected: isSelected,
                    selectedOpening: opening,
                    namesKind: item.showsCategory
                )
                .equatable()
                .id(item.id)
            }
        }
    }
}
