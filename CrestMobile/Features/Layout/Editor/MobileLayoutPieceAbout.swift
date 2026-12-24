import SwiftUI

/// What the picked piece is, and the ways it can be drawn, at the foot of the
/// tray.
struct MobileLayoutPieceAbout: View {
    // MARK: - Static Variables

    private static let choicesWidth: CGFloat = 480
    private static let textWidth: CGFloat = 560

    // MARK: - Variables

    let place: MobileLayoutMap.Place
    let model: MobileWindowLayoutModel
    let appearance: DeviceAppearance

    @Environment(\.dynamicTypeSize) private var textSize

    // MARK: - Actions - Drawing

    var body: some View {
        let summary = MobileLayoutPieceSummary(place.piece)
        let choices = MobileLayoutPieceChoice.all(for: place, model: model, appearance: appearance)
        VStack(alignment: .leading, spacing: CrestSpacing.small) {
            Text(summary.title)
                .font(CrestTypography.sectionHeading(at: textSize))
                .accessibilityAddTraits(.isHeader)
            if !choices.isEmpty {
                Picker(selection: chosen(among: choices)) {
                    ForEach(choices.indices, id: \.self) { index in
                        Text(choices[index].title).tag(Optional(index))
                    }
                } label: {
                    Text(summary.title)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(maxWidth: Self.choicesWidth)
            }
            if let about = summary.about {
                Text(about)
                    .font(CrestTypography.supportingBody(at: textSize))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: Self.textWidth, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func chosen(among choices: [MobileLayoutPieceChoice]) -> Binding<Int?> {
        Binding {
            choices.firstIndex(where: \.isChosen)
        } set: { index in
            guard let index, !choices[index].isChosen else { return }
            choices[index].choose()
        }
    }
}
