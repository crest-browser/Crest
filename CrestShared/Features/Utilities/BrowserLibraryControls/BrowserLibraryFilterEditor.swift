import SwiftUI

/// The core supplies the fields for the selected section and their choices.
struct BrowserLibraryFilterEditor: View {
    // MARK: - Variables

    let surface: BrowserUtilitySurface
    let chips: [LibraryChip]
    let editing: LibraryChip?
    let websites: [String]
    let apply: (LibraryChip) -> Void
    @State private var field: LibraryField?
    @State private var value: String
    @State private var excluded: Bool
    @State private var start: Date
    @State private var end: Date
    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var sizeClass
    @FocusState private var typing: Bool
    @State private var contentHeight: CGFloat = 0
    @State private var headingHeight: CGFloat = 44
    @Environment(\.browserInteractionCapabilities) private var capabilities

    // MARK: - Initializers

    init(
        surface: BrowserUtilitySurface, chips: [LibraryChip], websites: [String], chip: LibraryChip?,
        apply: @escaping (LibraryChip) -> Void
    ) {
        self.surface = surface
        self.chips = chips
        editing = chip
        self.websites = websites
        self.apply = apply
        _field = State(initialValue: chip?.field)
        _value = State(initialValue: chip?.value ?? "")
        _excluded = State(initialValue: chip?.excluded ?? false)
        _start = State(initialValue: chip?.start ?? .now)
        _end = State(initialValue: chip?.until?.addingTimeInterval(-1) ?? .now)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CrestSpacing.extraSmall) {
            heading
                .onGeometryChange(for: CGFloat.self) {
                    $0.size.height
                } action: {
                    headingHeight = $0
                }
            if let field, field.suggestsHosts {
                let matches = websites.filter { value.isEmpty || $0.localizedStandardContains(value) }
                if !matches.isEmpty {
                    scrolling {
                        LazyVStack(spacing: CrestSpacing.extraExtraSmall) {
                            ForEach(matches, id: \.self) { host in
                                row(host, symbol: field.symbol, selected: editing?.value == host) {
                                    submit(field, host)
                                }
                            }
                        }
                    }
                }
            } else if let field {
                if !field.choices.isEmpty { scrolling { choices(field) } }
            } else {
                scrolling { fields }
            }
        }
        .padding(CrestSpacing.small)
        #if os(macOS)
            // Let AppKit resize an open popover when the choice list changes.
            .frame(width: 268)
            .fixedSize(horizontal: false, vertical: true)
        #else
            // In a short Library sheet the keyboard can cover the anchor.
            // Let the compact editor move with the keyboard independently.
            .frame(idealWidth: 300, maxWidth: sizeClass == .compact ? .infinity : 300)
            .overlay(alignment: .topTrailing) {
                if sizeClass == .compact {
                    Button("Close", systemImage: "xmark", action: dismiss.callAsFunction)
                    .labelStyle(.iconOnly)
                    .buttonStyle(CrestChromeButtonStyle.circle(diameter: CrestLayout.touchHitTarget))
                    .padding(.trailing, CrestSpacing.small)
                }
            }
            .padding(sizeClass == .compact ? CrestSpacing.small : 0)
            .presentationCompactAdaptation(.sheet)
            .presentationDetents([.height(compactHeight)])
            .presentationContentInteraction(.scrolls)
        #endif
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: CrestSpacing.extraSmall) {
            if let field {
                Button {
                    self.field = nil
                    value = ""
                    excluded = false
                } label: {
                    Label(String(localized: field.label), systemImage: "chevron.backward")
                        .font(.callout.weight(.semibold))
                        .padding(.horizontal, CrestSpacing.small)
                        .frame(minHeight: target)
                }
                .buttonStyle(CrestChromeButtonStyle(controlSize: nil))
                .accessibilityHint("Back to filters")
                if !field.offersRange {
                    Picker("Filter", selection: $excluded) {
                        Text("Include").tag(false)
                        Text("Exclude").tag(true)
                    }
                    .labelsHidden().pickerStyle(.segmented)
                }
                if field.choices.isEmpty { input(field) }
            } else {
                Text(surface.filterLabel)
                    .font(.callout.weight(.semibold))
                    .padding(.horizontal, CrestSpacing.small)
                    .frame(minHeight: target)
                    .accessibilityAddTraits(.isHeader)
            }
        }
    }

    private var target: CGFloat {
        capabilities.supportsTouch ? CrestLayout.touchHitTarget : CrestLayout.pointerHitTarget
    }

    private var listHeight: CGFloat {
        let limit: CGFloat = capabilities.supportsTouch ? 330 : 310
        return contentHeight > 0 ? min(contentHeight, limit) : limit
    }

    /// Measure the heading and the choices separately so resizing the sheet
    /// cannot change the height it asks for when the keyboard appears.
    private var compactHeight: CGFloat {
        let hasChoices =
            field.map {
                !$0.choices.isEmpty
                    || ($0.suggestsHosts
                        && websites.contains { host in
                            value.isEmpty || host.localizedStandardContains(value)
                        })
            } ?? true
        return 4 * CrestSpacing.small + headingHeight + (hasChoices ? listHeight + CrestSpacing.extraSmall : 0)
    }

    /// Let a short list set the popover's ideal height. When space is tight,
    /// only the choices scroll, leaving the search and back button in reach.
    private func scrolling<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        ScrollView {
            content()
                .onGeometryChange(for: CGFloat.self) {
                    $0.size.height
                } action: {
                    contentHeight = $0
                }
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(minHeight: 0, idealHeight: listHeight, maxHeight: listHeight)
        .id(field)
    }

    private var fields: some View {
        VStack(spacing: CrestSpacing.extraExtraSmall) {
            HStack(spacing: CrestSpacing.extraSmall) {
                ForEach(surface.core.fields.filter { $0.suggestsHosts || $0.offersRange }, id: \.self) { item in
                    Button {
                        field = item
                    } label: {
                        HStack(spacing: CrestSpacing.extraSmall) {
                            Image(systemName: item.symbol)
                                .foregroundStyle(item.offersRange ? CrestBrandTheme.label : CrestBrandTheme.accentText)
                            Text(item.label).lineLimit(1)
                            mark(chips.contains { $0.field == item })
                        }
                        .font(.callout.weight(.medium))
                        .frame(maxWidth: .infinity, minHeight: max(target, 36))
                    }
                    .buttonStyle(CrestChromeButtonStyle(controlSize: nil, showsRestingFill: true))
                }
            }
            .padding(.bottom, CrestSpacing.extraSmall)
            ForEach(surface.core.fields.filter { !$0.suggestsHosts && !$0.offersRange }, id: \.self) { item in
                row(
                    String(localized: item.label), symbol: item.symbol, selected: chips.contains { $0.field == item },
                    opens: true
                ) { field = item }
            }
        }
    }

    private func choices(_ field: LibraryField) -> some View {
        VStack(spacing: CrestSpacing.extraExtraSmall) {
            ForEach(field.choices, id: \.self) { option in
                row(String(localized: option.title), symbol: option.symbol, selected: editing?.choice == option) {
                    apply(
                        LibraryChip(field: field, choice: option, value: "", excluded: excluded, start: nil, until: nil)
                    )
                }
            }
            if field.offersRange {
                Divider().padding(.vertical, CrestSpacing.extraSmall)
                DatePicker("From", selection: $start, in: ...Date.now, displayedComponents: .date)
                DatePicker("Through", selection: $end, in: ...Date.now, displayedComponents: .date)
                Button("Apply Range") {
                    let calendar = Calendar.autoupdatingCurrent
                    let until = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: end))
                    apply(
                        LibraryChip(
                            field: field, choice: nil, value: "", excluded: false,
                            start: calendar.startOfDay(for: start), until: until))
                }
                .buttonStyle(.borderedProminent)
                .disabled(Calendar.current.startOfDay(for: start) > end)
                .padding(.top, CrestSpacing.extraSmall)
            }
        }
    }

    private func input(_ field: LibraryField) -> some View {
        HStack(spacing: CrestSpacing.small) {
            textInput(field)
            Button("Apply") { submit(field, value) }
                .buttonStyle(.borderedProminent)
                #if os(iOS)
                    .controlSize(.large)
                #endif
                .disabled(value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding(.vertical, CrestSpacing.extraSmall)
    }

    private func textInput(_ field: LibraryField) -> some View {
        let entry = TextField(text: $value) { Text(field.label) }
            .focused($typing)
            .onAppear { typing = true }
            .onSubmit { submit(field, value) }
            .autocorrectionDisabled()
        #if os(iOS)
            return HStack(spacing: CrestSpacing.small) {
                Image(systemName: field.symbol)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                entry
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
            return entry.textFieldStyle(.roundedBorder)
        #endif
    }

    // MARK: - Actions - Filtering

    private func submit(_ field: LibraryField, _ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        apply(LibraryChip(field: field, choice: nil, value: trimmed, excluded: excluded, start: nil, until: nil))
    }

    private func row(_ title: String, symbol: String, selected: Bool, opens: Bool = false, action: @escaping () -> Void)
        -> some View
    {
        Button(action: action) {
            HStack(spacing: CrestSpacing.small) {
                Image(systemName: symbol)
                    .foregroundStyle(opens ? CrestBrandTheme.accentText : .secondary)
                    .frame(width: 20)
                Text(verbatim: title).lineLimit(1).truncationMode(.middle)
                Spacer(minLength: 0)
                mark(selected)
                if opens {
                    Image(systemName: "chevron.forward").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
                }
            }
            .font(.callout)
            .padding(.horizontal, CrestSpacing.small)
            .frame(minHeight: target)
        }
        .buttonStyle(CrestChromeButtonStyle(controlSize: nil))
        .help(title)
    }

    @ViewBuilder
    private func mark(_ selected: Bool) -> some View {
        if selected {
            Image(systemName: "checkmark")
                .font(.caption.weight(.bold))
                .foregroundStyle(CrestBrandTheme.accentText)
                .accessibilityLabel("Applied")
        }
    }
}
