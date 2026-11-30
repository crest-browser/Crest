import SwiftUI

/// Draws the sections the core publishes inside the platform's native Settings form.
struct BrowserSettingsCorePage: View {
    // MARK: - Variables

    let destination: BrowserSettingsDestination
    let openDestination: (SettingsDestination) -> Void
    let openSpace: (UUID, SettingsSpaceTab) -> Void
    let surfaces: BrowserSettingsSurfaceViews

    @StateObject private var presenter: BrowserSettingsPagePresenter

    // MARK: - Initializers

    init<Question: Query>(
        destination: BrowserSettingsDestination,
        core: CrestCore,
        question: Question,
        surfaces: BrowserSettingsSurfaceViews,
        openDestination: @escaping (SettingsDestination) -> Void = { _ in },
        openSpace: @escaping (UUID, SettingsSpaceTab) -> Void = { _, _ in }
    ) where Question.Answer == SettingsPageContentAnswer {
        self.destination = destination
        self.surfaces = surfaces
        self.openDestination = openDestination
        self.openSpace = openSpace
        _presenter = StateObject(wrappedValue: BrowserSettingsPagePresenter(core: core, question: question))
    }

    // MARK: - Actions - Drawing

    var body: some View {
        BrowserSettingsPane(destination) {
            ForEach(presenter.content?.sections ?? [], id: \.section) { section in
                sectionView(section)
                    .id(section.section)
            }
        }
        .alert(
            presenter.confirmation?.title ?? "",
            isPresented: Binding(
                get: { presenter.confirmation != nil },
                set: { if !$0 { presenter.confirmation = nil } }
            ),
            presenting: presenter.confirmation
        ) { confirmation in
            Button(confirmation.confirmTitle, role: confirmation.isDestructive ? .destructive : nil) {
                presenter.confirm(confirmation)
            }
            Button("Cancel", role: .cancel) {}
        } message: { confirmation in
            Text(confirmation.message)
        }
    }

    @ViewBuilder
    private func sectionView(_ section: SettingsPageSection) -> some View {
        if let surface = surfaces.wholeSection(section.section) {
            surface
        } else {
            Section {
                ForEach(section.rows, id: \.item) { row in
                    BrowserSettingsControlView(
                        row: row, presenter: presenter, surfaces: surfaces,
                        openDestination: openDestination, openSpace: openSpace
                    )
                }
            } header: {
                if let title = section.title { Text(title) }
            } footer: {
                if let footer = section.footer { Text(footer).crestFormFootnote() }
            }
        }
    }
}
