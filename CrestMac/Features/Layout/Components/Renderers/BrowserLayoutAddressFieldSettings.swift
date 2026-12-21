import SwiftUI

/// The address field's own settings in the editor's column: the buttons it
/// holds at each end, each kept at the edge or shown on hover, then what the
/// field shows and how it looks, the settings that were Settings ›
/// Appearance's. Down a rail the field is a button, with none of these.
struct BrowserLayoutAddressFieldSettings: View {
    // MARK: - Static Variables

    /// The most buttons a field holds, as the core allows.
    private static let mostHeldButtons = 6

    // MARK: - Variables

    let editing: BrowserLayoutPieceSettings

    private var appearance: BrowserDeviceAppearanceStore { editing.appearance }

    // MARK: - Actions - Presentation

    var body: some View {
        if editing.form?.isRail != true {
            if editing.piece.kind.holdsButtons {
                fieldButtons(of: editing.piece)
            }
            addressLook
        }
    }

    // MARK: - Actions - Held Buttons

    /// The buttons `field` holds at its start and at its end, each kept at
    /// the edge or shown on hover, and the buttons it may take.
    @ViewBuilder private func fieldButtons(of field: LayoutPiece) -> some View {
        let plan = editing.session.shown.map { BrowserLayoutPlan(editing: $0) }
        let holds = plan?.heldButtons(of: field) ?? field.holds ?? []
        BrowserLayoutSettingsSection(title: "Buttons at Start") {
            heldButtons(holds, leading: true, in: field, plan: plan)
        }
        BrowserLayoutSettingsSection(title: "Buttons at End") {
            heldButtons(holds, leading: false, in: field, plan: plan)
        }
    }
    /// The buttons at one end of `field`, and a menu adding another there.
    private func heldButtons(
        _ holds: [LayoutHeldButton], leading: Bool, in field: LayoutPiece, plan: BrowserLayoutPlan?
    ) -> some View {
        let available = BrowserLayoutEditorTray.offered.filter { $0.fitsInField && plan?.places($0) != true }
        return VStack(alignment: .leading, spacing: CrestSpacing.small) {
            ForEach(holds.filter { $0.leads == leading }) { held in
                heldRow(held, holds: holds, in: field)
            }
            Menu {
                ForEach(available, id: \.tag) { kind in
                    Button(String(localized: kind.title), systemImage: kind.symbol) {
                        let added = LayoutHeldButton(id: UUID(), kind: kind, leads: leading, showsOnHover: false)
                        editing.session.hold(holds + [added], in: field)
                    }
                }
                .crestMenuActionLabelStyle()
            } label: {
                Label("Add Button", systemImage: "plus")
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .disabled(available.isEmpty || holds.count >= Self.mostHeldButtons)
        }
    }
    /// One button the field holds: what it is, whether it keeps its room or
    /// shows on hover, and a menu moving it to the field's other end or out.
    private func heldRow(_ held: LayoutHeldButton, holds: [LayoutHeldButton], in field: LayoutPiece) -> some View {
        func changed(leads: Bool? = nil, showsOnHover: Bool? = nil) -> [LayoutHeldButton] {
            let moved = LayoutHeldButton(
                id: held.id, kind: held.kind, leads: leads ?? held.leads,
                showsOnHover: showsOnHover ?? held.showsOnHover)
            // A button moved to the other end goes nearest the address.
            guard leads != nil else { return holds.map { $0.id == held.id ? moved : $0 } }
            return holds.filter { $0.id != held.id } + [moved]
        }
        return HStack(spacing: CrestSpacing.small) {
            Label {
                Text(held.kind.title)
            } icon: {
                Image(systemName: held.kind.symbol)
            }
            .fontWeight(.semibold)
            .lineLimit(1)
            Spacer(minLength: CrestSpacing.small)
            Picker(
                "Shows",
                selection: Binding(
                    get: { held.showsOnHover }, set: { editing.session.hold(changed(showsOnHover: $0), in: field) })
            ) {
                Text("Always").tag(false)
                Text("On Hover").tag(true)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .controlSize(.small)
            .fixedSize()
            Menu {
                Group {
                    Button(
                        held.leads ? "Move to End" : "Move to Start",
                        systemImage: held.leads ? "arrow.right.to.line" : "arrow.left.to.line"
                    ) {
                        editing.session.hold(changed(leads: !held.leads), in: field)
                    }
                    Button("Remove from Field", systemImage: "minus.circle", role: .destructive) {
                        editing.session.hold(holds.filter { $0.id != held.id }, in: field)
                    }
                }
                .crestMenuActionLabelStyle()
            } label: {
                Image(systemName: "ellipsis")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel(Text("More for \(Text(held.kind.title))"))
        }
    }
    /// What the address field shows and how it looks: the settings that were
    /// Settings › Appearance's, on the piece they change.
    @ViewBuilder private var addressLook: some View {
        let address = appearance.address
        let display = Binding(
            get: { address.display },
            set: { display in withAnimation(CrestMotion.styleChange) { address.display = display } })
        BrowserLayoutSettingsSection(title: "Address") {
            Picker("Address", selection: display) {
                ForEach(BrowserAddressAppearance.Display.allCases, id: \.self) { choice in
                    Text((AddressDisplay.named(choice.rawValue) ?? .twoLines).title).tag(choice)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
        BrowserLayoutSettingsSection(
            title: "Fill", readout: address.fill.formatted(.percent.precision(.fractionLength(0)))
        ) {
            Slider(value: Binding(get: { address.fill }, set: { address.fill = $0 }), in: 0...1) {
                Text("Fill")
            }
            .labelsHidden()
        }
        BrowserLayoutSettingsSection(
            title: "Border", readout: address.border.formatted(.percent.precision(.fractionLength(0)))
        ) {
            Slider(value: Binding(get: { address.border }, set: { address.border = $0 }), in: 0...1) {
                Text("Border")
            }
            .labelsHidden()
        }
        BrowserLayoutSettingsOption(
            title: "Accent While Editing", note: "The ring around the field takes the Space’s colour as you type.",
            isOn: Binding(get: { address.usesAccentWhenEditing }, set: { address.usesAccentWhenEditing = $0 }))
        BrowserLayoutSettingsOption(
            title: "Grow Into the Palette",
            note: "The field grows into the command palette, rather than it opening in place.",
            isOn: Binding(
                get: { address.animatesIntoCommandPalette }, set: { address.animatesIntoCommandPalette = $0 }))
        BrowserLayoutSettingsOption(
            title: "Tint the Palette", note: "The palette’s selected row takes the Space’s colour.",
            isOn: Binding(
                get: { address.tintsPaletteWithSpaceAccent }, set: { address.tintsPaletteWithSpaceAccent = $0 }))
    }
}
