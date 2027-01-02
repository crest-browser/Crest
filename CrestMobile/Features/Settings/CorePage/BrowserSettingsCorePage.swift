import SwiftUI

/// Draws the sections the core publishes inside the platform's native Settings form.
struct BrowserSettingsCorePage: View {
    // MARK: - Variables

    let formDestination: BrowserSettingsDestination?
    let surfaces: BrowserSettingsSurfaceViews

    @State private var presenter: BrowserSettingsPagePresenter

    // MARK: - Initializers

    init<Question: Query>(
        formDestination: BrowserSettingsDestination? = nil,
        core: CrestCore,
        question: Question,
        surfaces: BrowserSettingsSurfaceViews
    ) where Question.Answer == SettingsPageContentAnswer {
        self.formDestination = formDestination
        self.surfaces = surfaces
        _presenter = State(initialValue: BrowserSettingsPagePresenter(core: core, question: question))
    }

    // MARK: - Actions - Drawing

    var body: some View {
        @Bindable var presenter = presenter
        Group {
            if let formDestination {
                BrowserSettingsPane(formDestination) { sectionViews }
            } else {
                sectionViews
            }
        }
        .browserSettingsConfirmation(
            $presenter.confirmation, titleVisibility: formDestination == .search ? .automatic : .visible)
    }

    private var sectionViews: some View {
        ForEach(presenter.content?.sections ?? [], id: \.section) { section in
            sectionView(section)
        }
    }

    @ViewBuilder
    private func sectionView(_ section: SettingsPageSection) -> some View {
        if let surface = section.wholeSurface {
            surface.drawn(by: surfaces, routing: presenter.content?.routing)
        } else {
            Section {
                ForEach(section.rows, id: \.item) { row in
                    BrowserSettingsControlView(row: row, presenter: presenter, surfaces: surfaces)
                }
                if section.section == .contentBlockingLevel, let error = surfaces.contentBlockingErrorDescription {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote)
                        .foregroundStyle(CrestColor.warning)
                }
            } header: {
                if let title = section.title { Text(title) }
            } footer: {
                if let footer = section.footer {
                    if section.section == .contentBlockingLevel {
                        Text(footer)
                    } else {
                        Text(footer).crestFormFootnote()
                    }
                }
            }
        }
    }
}
