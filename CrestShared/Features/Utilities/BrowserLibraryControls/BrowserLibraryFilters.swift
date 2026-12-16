import SwiftUI

extension LibraryChip: Hashable {
    func hash(into hasher: inout Hasher) {
        hasher.combine(field)
        hasher.combine(choice)
        hasher.combine(value)
        hasher.combine(excluded)
        hasher.combine(start)
        hasher.combine(until)
    }

    var title: String {
        let name: String
        if let choice {
            name = String(localized: choice.title)
        } else if let start, let until {
            name =
                start.formatted(date: .abbreviated, time: .omitted) + " – "
                + until.addingTimeInterval(-1).formatted(date: .abbreviated, time: .omitted)
        } else if field.suggestsHosts {
            name = value
        } else {
            name = String(localized: field.label) + " · " + value
        }
        return excluded ? String(localized: "Exclude \(name)") : name
    }
}

extension LibrarySelection {
    var count: Int { history.count + archive.count + downloads.count }

    var details: String {
        var lines: [String] = []
        if !history.isEmpty {
            lines.append(String(localized: "History entries: \(history.count)"))
            lines.append(
                String(localized: "All visits to these addresses are removed from this Space and its linked Spaces."))
        }
        if !archive.isEmpty { lines.append(String(localized: "Archived tabs: \(archive.count)")) }
        if !downloads.isEmpty {
            lines.append(String(localized: "Download records: \(downloads.count)"))
            lines.append(String(localized: "Downloaded files stay on disk."))
        }
        return lines.joined(separator: "\n")
    }
}

/// The filter strip stays outside the scrolling rows. Only an answer for
/// this exact request can supply a set of records to review.
struct BrowserLibraryFilters: View {
    // MARK: - Variables

    let surface: BrowserUtilitySurface
    @Binding var chips: [LibraryChip]
    let websites: [String]
    let selection: LibrarySelection?
    let remove: (LibrarySelection) -> Void

    @State private var editing: LibraryChip?
    @State private var adding = false
    @State private var review: LibrarySelection?
    @Bindable private var appearance = BrowserDeviceAppearanceStore.shared
    @Environment(\.browserInteractionCapabilities) private var capabilities

    private var height: CGFloat {
        capabilities.supportsTouch ? CrestLayout.touchHitTarget : CrestLayout.minimumHitTarget
    }

    var body: some View {
        VStack(spacing: CrestSpacing.extraExtraSmall) {
            HStack(spacing: CrestSpacing.extraSmall) {
                Button {
                    adding = true
                } label: {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: CrestSpacing.extraSmall) {
                            #if os(iOS)
                                Label("Filter", systemImage: "plus.circle")
                            #else
                                Text(surface.libraryViewTitle).fontWeight(.semibold)
                                Image(systemName: "plus.circle")
                            #endif
                        }.fixedSize()
                        Image(systemName: "plus.circle")
                    }
                    .padding(.horizontal, CrestSpacing.extraSmall)
                    .frame(height: height)
                }
                .accessibilityLabel(Text(surface.filterLabel))
                .help("Add Filter")
                .buttonStyle(CrestChromeButtonStyle(controlSize: nil))
                .crestPopover(isPresented: $adding, arrowEdge: .top) { editor(nil) }
                Spacer(minLength: 0)
                if let selection, selection.count > 0 {
                    Button {
                        review = selection
                    } label: {
                        ViewThatFits(in: .horizontal) {
                            Label("Clear \(selection.count)", systemImage: "trash").fixedSize()
                            Label("Clear \(selection.count)", systemImage: "trash").labelStyle(.iconOnly)
                        }
                        .lineLimit(1)
                        .padding(.horizontal, CrestSpacing.extraSmall)
                        .frame(height: height)
                    }
                    .buttonStyle(CrestChromeButtonStyle(controlSize: nil))
                    .confirmationDialog(
                        "Clear \(review?.count ?? 0) from \(Text(surface.libraryViewTitle))?",
                        isPresented: Binding(get: { review != nil }, set: { if !$0 { review = nil } }),
                        titleVisibility: .visible, presenting: review
                    ) { reviewed in
                        Button("Clear \(reviewed.count)", role: .destructive) { remove(reviewed) }
                        Button("Cancel", role: .cancel) {}
                    } message: { reviewed in
                        Text(verbatim: reviewed.details)
                    }
                }
                BrowserUtilityListLayoutSwitch(
                    layout: $appearance.libraryLayout, controlSize: CGSize(width: height, height: height))
            }
            .font(.callout)
            if !chips.isEmpty {
                HStack(spacing: CrestSpacing.extraSmall) {
                    ScrollViewReader { reader in
                        ScrollView(.horizontal) {
                            HStack(spacing: CrestSpacing.extraSmall) {
                                ForEach(chips, id: \.self) { chip in
                                    HStack(spacing: 0) {
                                        Button {
                                            editing = chip
                                        } label: {
                                            Label(chip.title, systemImage: chip.field.symbol)
                                                .lineLimit(1)
                                                .truncationMode(.middle)
                                                .frame(maxWidth: 165)
                                                .padding(.leading, CrestSpacing.small)
                                                .frame(height: height)
                                        }
                                        Button {
                                            chips.removeAll { $0 == chip }
                                        } label: {
                                            Image(systemName: "xmark").frame(width: height, height: height)
                                        }
                                        .accessibilityLabel("Remove \(chip.title)")
                                    }
                                    .background(CrestSpaceIconPickerTone.over(colorScheme).wellColor, in: Capsule())
                                    .buttonStyle(CrestChromeButtonStyle(controlSize: nil))
                                    .help(chip.title)
                                    .id(chip)
                                }
                            }
                            .font(.caption.weight(.medium))
                        }
                        .onChange(of: chips.last) { _, last in
                            if let last { reader.scrollTo(last, anchor: .trailing) }
                        }
                        .crestPopover(item: $editing, arrowEdge: .top) { editor($0) }
                    }
                    if chips.count > 1 {
                        Button {
                            chips = []
                        } label: {
                            Text("Reset").font(.caption.weight(.medium))
                                .padding(.horizontal, CrestSpacing.extraSmall)
                                .frame(height: height)
                        }
                        .buttonStyle(CrestChromeButtonStyle(controlSize: nil))
                        .accessibilityLabel("Reset Filters")
                    }
                }
            }
        }
        .padding(.horizontal, BrowserSidebarMetrics.layerInset)
        .padding(.vertical, CrestSpacing.extraSmall)
    }

    @Environment(\.colorScheme) private var colorScheme

    // MARK: - Actions - Filtering

    private func editor(_ old: LibraryChip?) -> some View {
        BrowserLibraryFilterEditor(surface: surface, chips: chips, websites: websites, chip: old) { new in
            chips.removeAll {
                $0 == old
                    || ($0.field == new.field
                        && (new.field.offersRange || ($0.choice == new.choice && $0.value == new.value)))
            }
            chips.append(new)
            adding = false
            editing = nil
        }
    }
}

extension LibraryChip: Identifiable {
    var id: Self { self }
}
