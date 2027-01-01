import SwiftUI

/// A form row that opens and closes the rows under it in place: its title,
/// and a chevron that turns down while they show. The caller keeps whether
/// it is open and draws the rows under it.
struct CrestFormDisclosureRow: View {
    // MARK: - Variables

    private let title: LocalizedStringKey
    @Binding private var isExpanded: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // MARK: - Initializers

    init(_ title: LocalizedStringKey, isExpanded: Binding<Bool>) {
        self.title = title
        _isExpanded = isExpanded
    }

    // MARK: - Actions - Drawing

    var body: some View {
        Button {
            withAnimation(CrestMotion.surface.unlessReducingMotion(reduceMotion)) { isExpanded.toggle() }
        } label: {
            HStack(spacing: CrestSpacing.small) {
                Text(title)
                Spacer(minLength: CrestSpacing.small)
                CrestFormDisclosureChevron(isExpanded: isExpanded)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityValue(isExpanded ? Text("Expanded") : Text("Collapsed"))
    }
}

#if DEBUG
    #Preview("Component") {
        @Previewable @State var isExpanded = false
        Form {
            Section {
                Toggle("Example switch", isOn: .constant(true))
                CrestFormDisclosureRow("Customize", isExpanded: $isExpanded)
                if isExpanded {
                    Toggle("Example option", isOn: .constant(true))
                }
            }
        }
        .frame(width: 390, height: 320)
    }
#endif
