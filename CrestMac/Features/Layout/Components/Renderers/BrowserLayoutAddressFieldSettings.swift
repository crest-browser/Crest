import SwiftUI

/// The address field's own settings in the editor's column: the buttons it
/// holds at each end, each kept at the edge or shown on hover, then what the
/// field shows and how it looks, the settings that were Settings ›
/// Appearance's. Down a rail the field is a button, with none of these.
struct BrowserLayoutAddressFieldSettings: View {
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
        let holds = field.holds ?? []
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
                heldRow(held)
            }
            Menu {
                ForEach(available, id: \.tag) { kind in
                    Button(String(localized: kind.title), systemImage: kind.symbol) {
                        editing.session.hold(kind, in: field, leads: leading)
                    }
                }
                .crestMenuActionLabelStyle()
            } label: {
                Label("Add Button", systemImage: "plus")
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .disabled(available.isEmpty || holds.count >= field.kind.mostHeld)
        }
    }
    /// One button the field holds: what it is, whether it keeps its room or
    /// shows on hover, and a menu moving it to the field's other end or out.
    private func heldRow(_ held: LayoutHeldButton) -> some View {
        HStack(spacing: CrestSpacing.small) {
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
                    get: { held.showsOnHover },
                    set: { editing.session.set(held, leads: held.leads, showsOnHover: $0) })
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
                        editing.session.set(held, leads: !held.leads, showsOnHover: held.showsOnHover)
                    }
                    Button("Remove from Field", systemImage: "minus.circle", role: .destructive) {
                        editing.session.remove(id: held.id)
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
