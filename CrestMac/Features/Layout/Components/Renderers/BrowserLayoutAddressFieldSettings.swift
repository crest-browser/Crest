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
        let holds = field.holds ?? []
        let offers = editing.session.offers(for: field)
        BrowserLayoutSettingsSection(title: "Buttons at Start") {
            heldButtons(holds, leading: true, in: field, offers: offers)
        }
        BrowserLayoutSettingsSection(title: "Buttons at End") {
            heldButtons(holds, leading: false, in: field, offers: offers)
        }
    }
    /// The buttons at one end of `field`, and a menu adding one of `offers`
    /// there, by section, the actions the core says it may still take.
    private func heldButtons(
        _ holds: [LayoutHeldButton], leading: Bool, in field: LayoutPiece, offers: [LayoutActionSection]
    ) -> some View {
        VStack(alignment: .leading, spacing: CrestSpacing.small) {
            ForEach(holds.filter { $0.leads == leading }) { held in
                heldRow(held)
            }
            Menu {
                ForEach(offers, id: \.section) { section in
                    Menu(String(localized: section.section.title), systemImage: section.section.symbol) {
                        ForEach(section.actions.map { BrowserLayoutPart($0.command) }, id: \.self) { part in
                            Button(String(localized: part.title), systemImage: part.symbol) {
                                guard let command = part.command else { return }
                                editing.session.hold(command, in: field, leads: leading)
                            }
                        }
                        .crestMenuActionLabelStyle()
                    }
                }
                .crestMenuActionLabelStyle()
            } label: {
                Label("Add Button", systemImage: "plus")
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .disabled(offers.isEmpty)
        }
    }
    /// One button the field holds: what it is, whether it keeps its room or
    /// shows on hover, and a menu moving it to the field's other end or out.
    private func heldRow(_ held: LayoutHeldButton) -> some View {
        HStack(spacing: CrestSpacing.small) {
            Label {
                Text(held.part.title)
            } icon: {
                Image(systemName: held.part.symbol)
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
                        systemImage: held.leads ? "arrow.forward.to.line" : "arrow.backward.to.line"
                    ) {
                        editing.session.set(held, leads: !held.leads, showsOnHover: held.showsOnHover)
                    }
                    if held.command.button?.view.mayHide == true {
                        Toggle(
                            String(localized: BrowserLayoutActionSettings.title), systemImage: "eye.slash",
                            isOn: Binding(
                                get: { held.hides }, set: { editing.session.setHides(held.id, $0) }))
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
            .accessibilityLabel(Text("More for \(Text(held.part.title))"))
        }
    }
    /// What the address field shows and how it looks: the settings that were
    /// Settings › Appearance's, on the piece they change.
    @ViewBuilder private var addressLook: some View {
        let address = appearance.address
        let display = Binding(
            get: { address.display },
            set: { display in
                CrestMotion.perform(.styleChange) { appearance.send(ChooseAddressDisplay(display: display)) }
            })
        BrowserLayoutSettingsSection(title: "Address") {
            Picker("Address", selection: display) {
                ForEach(AddressDisplay.all, id: \.self) { choice in
                    Text(choice.title).tag(choice)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
        BrowserLayoutSettingsSection(
            title: "Fill", readout: address.fill.formatted(.percent.precision(.fractionLength(0)))
        ) {
            Slider(
                value: appearance.binding(address.fill) { SetAppearanceNumber(number: .addressFill, value: $0) },
                in: 0...1
            ) {
                Text("Fill")
            }
            .labelsHidden()
        }
        BrowserLayoutSettingsSection(
            title: "Border", readout: address.border.formatted(.percent.precision(.fractionLength(0)))
        ) {
            Slider(
                value: appearance.binding(address.border) { SetAppearanceNumber(number: .addressBorder, value: $0) },
                in: 0...1
            ) {
                Text("Border")
            }
            .labelsHidden()
        }
        BrowserLayoutSettingsOption(
            title: "Accent While Editing", note: "The ring around the field takes the Space’s color as you type.",
            isOn: appearance.binding(address.usesAccentWhenEditing) {
                SetAppearanceSwitch(choice: .usesAccentWhenEditing, isOn: $0)
            })
        BrowserLayoutSettingsOption(
            title: "Grow Into the Palette",
            note: "The field grows into the command palette, rather than it opening in place.",
            isOn: appearance.binding(address.animatesIntoCommandPalette) {
                SetAppearanceSwitch(choice: .animatesIntoCommandPalette, isOn: $0)
            })
        if editing.form?.standsInBar == true {
            // Only a field along the window's top or bottom has room for the
            // palette beside it.
            BrowserLayoutSettingsSection(title: "New Tab Palette") {
                Picker(
                    "New Tab Palette",
                    selection: appearance.binding(address.opensNewTabAtField) {
                        SetAppearanceSwitch(choice: .opensNewTabAtField, isOn: $0)
                    }
                ) {
                    Text("Centered").tag(false)
                    Text("At the Field").tag(true)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
        }
        BrowserLayoutSettingsOption(
            title: "Tint the Palette", note: "The palette’s selected row takes the Space’s color.",
            isOn: appearance.binding(address.tintsPaletteWithSpaceAccent) {
                SetAppearanceSwitch(choice: .tintsPaletteWithSpaceAccent, isOn: $0)
            })
    }
}
