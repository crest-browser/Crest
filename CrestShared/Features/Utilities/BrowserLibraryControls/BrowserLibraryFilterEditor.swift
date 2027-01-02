import SwiftUI

/// The Library's filter flyout, drawn as Site Controls are. Its first page
/// lists the fields the selected view offers on cards, each row showing what
/// it filters by now; each field opens a page of its own, with Back, that
/// adds or changes one filter, and Date's custom range opens a calendar.
/// The core supplies the fields and their choices. The flyout is as tall as
/// what its page shows, and only a long list scrolls.
struct BrowserLibraryFilterEditor: View {
    // MARK: - Types

    /// The page the flyout shows.
    private enum Page: Hashable {
        case fields
        case field(LibraryField)
        case range(LibraryField)

        /// How far into the flyout the page is, so a deeper page slides in
        /// from the trailing edge and a shallower one from the leading.
        var depth: Int {
            switch self {
            case .fields: 0
            case .field: 1
            case .range: 2
            }
        }
    }

    // MARK: - Static Variables

    /// The flyout's width on the Mac and in an iPad popover.
    private static let width: CGFloat = 300

    // MARK: - Variables

    let browser: BrowserStore
    let draft: LibraryDraft?
    let surface: BrowserUtilitySurface
    let chips: [LibraryChip]
    let editing: LibraryChip?
    let apply: (LibraryFilterEdit) -> Void
    let close: () -> Void

    @State private var offered: (question: LibraryFilterOptions, rows: [LibraryFilterOption])?
    @State private var page: Page
    @State private var goesBack = false
    @State private var value: String
    @State private var excluded: Bool
    @State private var rangeStart: Date?
    @State private var rangeEnd: Date?
    @State private var compactHeight: CGFloat = 320
    @FocusState private var typing: Bool
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var metrics: SiteControlsMetrics {
        isSheet ? .sheet : .popover
    }

    /// Whether the flyout is an iPhone's sheet rather than a popover.
    private var isSheet: Bool {
        #if os(iOS)
            sizeClass == .compact
        #else
            false
        #endif
    }

    /// The tallest a page's list grows before it scrolls.
    private var listLimit: CGFloat { isSheet ? 360 : 300 }

    // MARK: - Initializers

    init(
        browser: BrowserStore, draft: LibraryDraft?, surface: BrowserUtilitySurface, chips: [LibraryChip],
        chip: LibraryChip?,
        apply: @escaping (LibraryFilterEdit) -> Void, close: @escaping () -> Void
    ) {
        self.browser = browser
        self.draft = draft
        self.surface = surface
        self.chips = chips
        editing = chip
        self.apply = apply
        self.close = close
        let opened: Page =
            if let chip {
                chip.start != nil ? .range(chip.field) : .field(chip.field)
            } else {
                .fields
            }
        _page = State(initialValue: opened)
        // A website is picked from the list, which opens unfiltered; text
        // opens as it was typed, to change it.
        _value = State(initialValue: chip?.field.namesText == true ? chip?.value ?? "" : "")
        _excluded = State(initialValue: chip?.excluded ?? false)
        let calendar = Calendar.autoupdatingCurrent
        let today = calendar.startOfDay(for: .now)
        _rangeStart = State(initialValue: chip?.start ?? today)
        _rangeEnd = State(
            initialValue: chip?.until.map { calendar.startOfDay(for: $0.addingTimeInterval(-1)) } ?? today)
    }

    // MARK: - Actions - Drawing

    var body: some View {
        ZStack(alignment: .top) {
            pageView(page)
                .id(page)
                .transition(transition)
        }
        .animation(CrestMotion.navigation.unlessReducingMotion(reduceMotion), value: page)
        .task(id: question) { await loadOptions() }
        .environment(\.siteControlsMetrics, metrics)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(surface.filterLabel))
        #if os(macOS)
            .frame(width: Self.width)
            // A page is as tall as it needs, so AppKit sizes the popover to
            // it; the popover hangs from its control and grows downward.
            .fixedSize(horizontal: false, vertical: true)
        #else
            .frame(idealWidth: Self.width, maxWidth: isSheet ? .infinity : Self.width)
            .fixedSize(horizontal: false, vertical: !isSheet)
            .onGeometryChange(for: CGFloat.self, of: \.size.height) { compactHeight = $0 }
            .presentationCompactAdaptation(.sheet)
            .presentationDetents([.height(compactHeight)])
            .presentationContentInteraction(.scrolls)
        #endif
    }

    /// A deeper page comes in from the trailing edge and a shallower one
    /// from the leading edge, over the page it replaces, which fades; with
    /// Reduce Motion they only fade, as Site Controls' pages do.
    private var transition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .asymmetric(
            insertion: .move(edge: goesBack ? .leading : .trailing).combined(with: .opacity), removal: .opacity)
    }

    @ViewBuilder
    private func pageView(_ page: Page) -> some View {
        VStack(alignment: .leading, spacing: metrics.tileSpacing) {
            switch page {
            case .fields:
                header(Text(surface.filterLabel))
                fieldsPage
            case .field(let field):
                header(Text(field.label), back: true)
                fieldPage(field)
            case .range:
                header(
                    Text("Custom Range"), subtitle: Text(verbatim: rangeTitle), back: true,
                    applyRange: applyRange)
                SiteControlsRowGroup {
                    BrowserLibraryDateRange(start: $rangeStart, end: $rangeEnd)
                        .padding(.vertical, CrestSpacing.extraSmall)
                }
            }
        }
        .padding(metrics.padding)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .top)
    }

    /// A page's title in Crest's display face, centred over its rows, with
    /// Back and Apply as round glass buttons at its corners, Apply on Crest
    /// blue as Site Controls' Done is. A sheet closes from its trailing
    /// corner where the page has nothing to apply.
    private func header(
        _ title: Text, subtitle: Text? = nil, back: Bool = false, applyRange: (() -> Void)? = nil
    ) -> some View {
        ZStack {
            VStack(spacing: 1) {
                title
                    .font(metrics.pageTitleFont)
                    .lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
                if let subtitle {
                    subtitle
                        .font(metrics.detailFont)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .contentTransition(.numericText())
                }
            }
            .padding(.horizontal, metrics.glassIconSize + CrestSpacing.medium)
            HStack {
                if back {
                    SiteControlsGlassIconButton(title: "Back", symbol: "chevron.backward", action: goBack)
                        .keyboardShortcut(.cancelAction)
                        .accessibilityIdentifier("library-filter-back")
                }
                Spacer()
                if let applyRange {
                    SiteControlsGlassIconButton(
                        title: "Apply Range", symbol: "checkmark", isProminent: true, action: applyRange
                    )
                    .keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("library-filter-apply-range")
                } else if isSheet {
                    SiteControlsGlassIconButton(title: "Close", symbol: "xmark", action: close)
                }
            }
        }
        .frame(minHeight: metrics.glassIconSize + 4)
        .padding(.bottom, metrics.sectionSpacing - metrics.tileSpacing)
    }

    // MARK: - Actions - Fields

    /// Website and Date on the first card, the view's other fields on the
    /// second, each showing what it filters by now.
    /// The view's fields, a short set the page shows whole, so it never
    /// scrolls.
    private var fieldsPage: some View {
        VStack(spacing: metrics.tileSpacing) {
            ForEach(surface.fieldGroups, id: \.self) { fields in
                fieldGroup(fields)
            }
        }
    }

    @ViewBuilder
    private func fieldGroup(_ fields: [LibraryField]) -> some View {
        if !fields.isEmpty {
            SiteControlsRowGroup {
                ForEach(fields, id: \.self) { field in
                    let applied = chips.filter { $0.field == field }
                    SiteControlsRow(
                        title: Text(field.label), symbol: field.symbol,
                        symbolTint: applied.isEmpty ? nil : CrestBrandTheme.accentText,
                        action: { open(.field(field)) }
                    ) {
                        SiteControlsRowValue(
                            value: applied.count == 1 ? applied[0].summary : applied.isEmpty ? nil : "\(applied.count)",
                            compactValue: applied.isEmpty ? nil : "\(applied.count)", showsChevron: true)
                    }
                    .accessibilityIdentifier("library-filter-field-\(field.name)")
                }
            }
        }
    }

    // MARK: - Actions - Field

    @ViewBuilder
    private func fieldPage(_ field: LibraryField) -> some View {
        if !field.offersRange {
            Picker("Filter", selection: $excluded) {
                Text("Include").tag(false)
                Text("Exclude").tag(true)
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            .frame(maxWidth: .infinity)
            #if os(iOS)
                .controlSize(.large)
            #endif
        }
        if field.acceptsText {
            entry(field)
        }
        if let offered, offered.question == question, !offered.rows.isEmpty {
            scrollingCard {
                ForEach(offered.rows, id: \.chip) { option in
                    optionRow(option)
                }
            }
        }
        if field.offersRange {
            SiteControlsRowGroup {
                SiteControlsRow(
                    title: Text("Custom Range"), symbol: "calendar.badge.clock",
                    symbolTint: editing?.start != nil ? CrestBrandTheme.accentText : nil,
                    action: { open(.range(field)) }
                ) {
                    SiteControlsRowValue(
                        value: editing?.start != nil ? editing?.name : nil, showsChevron: true)
                }
                .accessibilityIdentifier("library-filter-custom-range")
            }
        }
    }

    /// The questions for the previous field, text or Space cannot supply
    /// rows for this one, even if a long history is still being searched.
    private var question: LibraryFilterOptions? {
        guard case .field(let field) = page, let draft else { return nil }
        return LibraryFilterOptions(
            workspaceID: browser.family.workspaceID, spaceID: draft.spaceID, surface: surface, field: field,
            text: value, excluded: excluded, visit: draft.visit, websiteLimit: nil)
    }

    private func loadOptions() async {
        guard let question else {
            offered = nil
            return
        }
        let rows = await Task.detached(priority: .userInitiated) { [core = browser.core] in
            (try? core.query(question)) ?? []
        }.value
        guard !Task.isCancelled else { return }
        offered = (question, rows)
    }

    @ViewBuilder
    private func optionRow(_ option: LibraryFilterOption) -> some View {
        let chip = option.chip
        let row = SiteControlsRow(
            title: Text(verbatim: option.typed ? chip.title : chip.name), symbol: option.symbol,
            symbolTint: option.typed ? CrestBrandTheme.accentText : nil,
            action: { apply(.pickLibraryFilter(PickLibraryFilter(chip: chip, fromWebsiteMenu: false))) },
            trailing: {
                if option.typed {
                    Image(systemName: "return")
                        .font(metrics.valueFont)
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                } else if option.applied {
                    Image(systemName: "checkmark")
                        .font(metrics.valueFont.weight(.semibold))
                        .foregroundStyle(CrestBrandTheme.accentText)
                        .accessibilityLabel("Applied")
                }
            })
        if option.typed {
            row.accessibilityHint("Add Filter")
        } else if chip.field.suggestsHosts {
            row.help(chip.value)
        } else {
            row
        }
    }

    /// What a field that looks for text takes: on the Mac, the design
    /// system's search field; on iPhone and iPad, the glass capsule the
    /// Library's other fields stand on there.
    private func entry(_ field: LibraryField) -> some View {
        let text = TextField(text: $value) { Text(field.label) }
            .onAppear { typing = true }
            .onSubmit { submit(field, value) }
            .autocorrectionDisabled()
        #if os(iOS)
            return HStack(spacing: CrestSpacing.small) {
                Image(systemName: field.symbol)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                text
                    .focused($typing)
                    .textFieldStyle(.plain)
                    .textInputAutocapitalization(.never)
                    .submitLabel(.done)
                if !value.isEmpty {
                    BrowserSidebarAddressClearButton(text: $value)
                }
            }
            .padding(.horizontal, CrestFieldMetrics.horizontalPadding)
            .frame(minHeight: CrestFieldMetrics.touchSearchHeight)
            .contentShape(Capsule())
            .onTapGesture { typing = true }
            .crestGlass(in: Capsule())
        #else
            return CrestSearchField(text: $value, isFocused: $typing) { text }
        #endif
    }

    /// Rows on one card that keeps its corners while a long list scrolls
    /// inside it, as a group of rows lies on a card of Site Controls, under
    /// the Library's overlay scroll bar, so no bar takes the rows' width.
    private func scrollingCard(@ViewBuilder rows: () -> some View) -> some View {
        let shape = RoundedRectangle(cornerRadius: metrics.cardRadius, style: .continuous)
        return SiteControlsHeightLimit(maxHeight: listLimit) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    rows()
                }
                .padding(.horizontal, metrics.cardPadding)
                .padding(.vertical, metrics.cardInset)
            }
            .scrollBounceBehavior(.basedOnSize)
            .modifier(BrowserPlatformUtilityScrollStyle())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CrestColor.chromeSurface, in: shape)
        .clipShape(shape)
    }

    // MARK: - Actions - Navigation

    private func open(_ next: Page) {
        goesBack = false
        if case .field = next, case .fields = page {
            value = ""
            excluded = false
        }
        page = next
    }

    private func goBack() {
        goesBack = true
        page = page.depth == 2 ? (pageField.map(Page.field) ?? .fields) : .fields
    }

    private var pageField: LibraryField? {
        switch page {
        case .fields: nil
        case .field(let field), .range(let field): field
        }
    }

    // MARK: - Actions - Filtering

    private var rangeTitle: String {
        guard let rangeStart else { return "" }
        return LibraryChip.days(from: rangeStart, through: rangeEnd ?? rangeStart)
    }

    private func submit(_ field: LibraryField, _ text: String) {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        apply(.typeLibraryFilter(TypeLibraryFilter(field: field, text: text, excluded: excluded)))
    }

    /// Applies the days chosen, both ends included: the chip keeps the
    /// midnight after the last, even across a daylight saving change.
    private func applyRange() {
        guard let rangeStart else { return }
        let calendar = Calendar.autoupdatingCurrent
        let first = calendar.startOfDay(for: rangeStart)
        guard
            let until = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: rangeEnd ?? rangeStart)),
            first < until
        else { return }
        apply(.setLibraryDateRange(SetLibraryDateRange(start: first, until: until)))
    }
}
