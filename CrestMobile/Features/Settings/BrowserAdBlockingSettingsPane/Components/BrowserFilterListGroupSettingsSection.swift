import SwiftUI

/// The switches and update status of the lists in one built-in group.
struct BrowserFilterListGroupSettingsSection: View {
    // MARK: - Variables

    let core: CrestCore
    let group: FilterListGroup

    // MARK: - Actions - Drawing

    var body: some View {
        Section {
            ForEach(core.state.filterLists.lists.filter { $0.list.group == group }, id: \.list) { state in
                row(state)
            }
        } header: {
            Text(group.title)
        }
        .disabled(!core.state.filterLists.level.blocksContent)
    }

    // MARK: - Actions - Lists

    private func row(_ state: FilterListState) -> some View {
        let enabled = Binding(
            get: { state.isOn },
            set: { isOn in _ = try? core.send(SetFilterList(list: state.list, isOn: isOn)) }
        )
        return Toggle(isOn: enabled) {
            VStack(alignment: .leading, spacing: CrestFormRowMetrics.titleSpacing) {
                Text(state.list.title)
                if state.isOn, state.isFailing {
                    Text("Couldn’t update")
                        .font(CrestTypography.metadata)
                        .foregroundStyle(CrestColor.textSecondary)
                }
            }
        }
    }
}
