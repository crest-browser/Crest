import SwiftUI

/// Draws the sections the core publishes inside the platform's native Settings form.
struct BrowserSettingsCorePage: View {
    // MARK: - Variables

    let destination: BrowserSettingsDestination
    let openDestination: (SettingsDestination) -> Void
    let openSpace: ((UUID, SettingsSpaceTab) -> Void)?
    let surfaces: BrowserSettingsSurfaceViews
    let wrapsForm: Bool
    let hidesSpaceLock: Bool
    let hidesSpaceBrowsingLinks: Bool

    @State private var presenter: BrowserSettingsPagePresenter

    // MARK: - Initializers

    init<Question: Query>(
        destination: BrowserSettingsDestination,
        core: CrestCore,
        question: Question,
        surfaces: BrowserSettingsSurfaceViews,
        openDestination: @escaping (SettingsDestination) -> Void = { _ in },
        openSpace: ((UUID, SettingsSpaceTab) -> Void)? = nil,
        wrapsForm: Bool = true,
        hidesSpaceLock: Bool = false,
        hidesSpaceBrowsingLinks: Bool = false
    ) where Question.Answer == SettingsPageContentAnswer {
        self.destination = destination
        self.surfaces = surfaces
        self.openDestination = openDestination
        self.openSpace = openSpace
        self.wrapsForm = wrapsForm
        self.hidesSpaceLock = hidesSpaceLock
        self.hidesSpaceBrowsingLinks = hidesSpaceBrowsingLinks
        _presenter = State(initialValue: BrowserSettingsPagePresenter(core: core, question: question))
    }

    // MARK: - Actions - Drawing

    var body: some View {
        Group {
            if wrapsForm {
                BrowserSettingsPane(destination) { sectionViews }
            } else {
                sectionViews
            }
        }
        .confirmationDialog(
            presenter.confirmation?.title ?? "",
            isPresented: Binding(
                get: { presenter.confirmation != nil },
                set: { if !$0 { presenter.confirmation = nil } }
            ),
            titleVisibility: destination == .search ? .automatic : .visible,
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

    private var sectionViews: some View {
        let sections = (presenter.content?.sections ?? []).filter { section in
            (openSpace != nil || section.section != .spacesPrivacy)
                && (!hidesSpaceLock || section.section != .spaceLock)
                && (!hidesSpaceBrowsingLinks || ![.spaceAutofill, .spaceDownloads].contains(section.section))
        }
        return ForEach(sections, id: \.searchAnchor) { section in
            sectionView(section)
        }
    }

    /// A section with its heading, or without one where it has none. The
    /// choice is made around the `Section` rather than inside its header: a
    /// scroll can't find a section by its `id` through an `if` in its header.
    @ViewBuilder
    private func sectionView(_ section: SettingsPageSection) -> some View {
        if let surface = BrowserSettingsSurfaceViews.wholeSection(section.section) {
            surface.drawn(by: surfaces)
                .environment(\.browserSettingsDrawnSection, section.searchAnchor)
        } else if let title = section.title {
            Section {
                rows(of: section)
            } header: {
                Text(title)
            } footer: {
                footer(of: section)
            }
            .browserSettingsSection(section.searchAnchor)
        } else {
            Section {
                rows(of: section)
            } footer: {
                footer(of: section)
            }
            .browserSettingsSection(section.searchAnchor)
        }
    }

    @ViewBuilder
    private func rows(of section: SettingsPageSection) -> some View {
        ForEach(section.rows, id: \.item) { row in
            BrowserSettingsControlView(
                row: row, presenter: presenter, surfaces: surfaces,
                openDestination: openDestination, openSpace: openSpace
            )
        }
        if section.section == .contentBlockingLevel, let error = surfaces.contentBlockingErrorDescription {
            Label(error, systemImage: "exclamationmark.triangle.fill")
                .font(.footnote)
                .foregroundStyle(CrestColor.warning)
        }
    }

    @ViewBuilder
    private func footer(of section: SettingsPageSection) -> some View {
        if let footer = section.footer {
            if section.section == .contentBlockingLevel {
                Text(footer)
            } else {
                Text(footer).crestFormFootnote()
            }
        }
    }
}
