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
        return ForEach(sections, id: \.section) { section in
            // A whole-section surface draws its own rows, which a link can
            // reach only as far as their section.
            sectionView(section)
                .browserSettingsTargetScroll(
                    section.section,
                    rows: BrowserSettingsSurfaceViews.wholeSection(section.section) == nil
                        ? section.rows.map(\.item) : nil)
        }
    }

    /// The page a row's link opens, or nil where the page belongs to one
    /// Space, or is drawn on a tab of one, and a link can't name its rows.
    private var linkDestination: SettingsDestination? {
        destination == .spaces || SettingsSpaceTab.all.contains { $0.destination == destination } ? nil : destination
    }

    @ViewBuilder
    private func sectionView(_ section: SettingsPageSection) -> some View {
        if let surface = BrowserSettingsSurfaceViews.wholeSection(section.section) {
            surface.drawn(by: surfaces)
        } else {
            Section {
                ForEach(section.rows, id: \.item) { row in
                    BrowserSettingsControlView(
                        row: row, presenter: presenter, surfaces: surfaces,
                        openDestination: openDestination, openSpace: openSpace,
                        link: linkDestination.map {
                            BrowserSettingsControlView.Link(destination: $0, section: section.section)
                        }
                    )
                    .id(row.item)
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
