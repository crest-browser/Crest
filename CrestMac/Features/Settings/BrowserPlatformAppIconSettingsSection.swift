import SwiftUI

struct BrowserPlatformAppIconSettingsSection: View {
    // MARK: - Static Variables

    /// An icon's corner, as the icon's own rounding draws it at the size the
    /// choice shows it.
    private static let iconCornerRadius: CGFloat = 13

    // MARK: - Variables

    @AppStorage(BrowserMacAppIconAssets.preferenceKey, store: BrowserMacDockTile.shared.defaults)
    private var selectedName = ""
    /// The custom icon's colors as kept, which the Dock tile plug-in reads.
    @AppStorage(BrowserMacCustomAppIcon.preferenceKey, store: BrowserMacDockTile.shared.defaults)
    private var storedCustomIcon: Data?
    /// Whether every icon follows the system's appearance or keeps to one.
    @AppStorage(BrowserMacAppIconAssets.appearancePreferenceKey, store: BrowserMacDockTile.shared.defaults)
    private var appearanceName = BrowserAppearanceMode.standard.name
    @State private var appearanceRevision = 0
    /// Whether the custom icon's banners move together on the wheel, keeping
    /// their harmony: linked by a harmony, picked or shuffled, unlinked by a
    /// shuffle whose banners each stand on their own, and otherwise as the
    /// person sets it.
    @State private var linksColors = true
    @State private var appearanceObserver: BrowserMacAppIconAppearanceObserver?

    var body: some View {
        CrestSettingsGroup(
            "App icon",
            settings: [resettable, appearanceResettable]
        ) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 78), spacing: 12)], spacing: 16) {
                iconChoice(name: "", title: "Crest")
                // A house that wears Crest's own icon is the choice above.
                ForEach(SpaceHouse.all.filter { $0.appIconName != nil }, id: \.self) { house in
                    if let icon = house.appIconName {
                        iconChoice(name: icon, title: house.title)
                    }
                }
                iconChoice(name: BrowserMacCustomAppIcon.name, title: "Custom")
            }
            .padding(.vertical, 8)
            if selectedName == BrowserMacCustomAppIcon.name {
                customColors
            }
            appearancePicker
        }
        .onAppear {
            followCustomHarmony()
            appearanceObserver = BrowserMacAppIconAppearanceObserver {
                BrowserMacAppIconAssets.invalidateSystemAppearanceCache()
                appearanceRevision += 1
            }
        }
        .onDisappear {
            appearanceObserver?.stop()
            appearanceObserver = nil
        }
    }

    private var resettable: CrestResettableSetting {
        CrestResettableSetting(title: "App icon", isDefault: selectedName.isEmpty && storedCustomIcon == nil) {
            BrowserMacDockTile.shared.resetIcon()
        }
    }

    private var appearanceResettable: CrestResettableSetting {
        CrestResettableSetting(title: "Appearance", isDefault: appearance == .standard) {
            BrowserMacDockTile.shared.keep(.standard)
        }
    }

    /// The appearance every icon takes.
    private var appearance: BrowserAppearanceMode {
        BrowserMacAppIconAssets.appearance(named: appearanceName)
    }

    /// Whether the icons show as on a light or a dark Dock, as the Dock
    /// itself decides.
    private var iconColorScheme: ColorScheme {
        BrowserMacAppIconAssets.colorScheme(for: appearance)
    }

    /// The custom icon as kept, or Crest's own banners before a person
    /// picked any, or when what is kept can't be read.
    private var customIcon: BrowserMacCustomAppIcon {
        BrowserMacCustomAppIcon.decoded(from: storedCustomIcon) ?? .starting
    }

    /// The custom icon's banners in one well, top to bottom, which the
    /// popover's wheel moves together or one by one.
    private var customFill: Binding<CrestColorFill> {
        Binding(
            get: { CrestColorFill(customIcon.colors) },
            // Moved one by one, the banners leave their harmony.
            set: { wear(customIcon.recolored($0.colors, movingTogether: linksColors)) }
        )
    }

    /// The custom icon's colors: a random icon, and the well, whose popover
    /// shows the icon it covers, the arrangements of its banners and a random
    /// icon too.
    private var customColors: some View {
        // The title and the well share one center line, as the well is taller
        // than a line of text, as a Space's color wells do.
        HStack(spacing: CrestSpacing.small) {
            Text("Colors")
            Spacer(minLength: CrestSpacing.medium)
            shuffleButton
                .buttonStyle(CrestChromeButtonStyle())
                .accessibilityIdentifier("app-icon-custom-shuffle")
            colorWell
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("app-icon-custom-colors")
    }

    /// The well of the custom icon's banners. The icon always has its three
    /// solid banners.
    private var colorWell: some View {
        CrestColorWell(
            title: "Colors", fill: customFill, editsShape: false, link: $linksColors, preview: iconPreview
        ) {
            HStack(spacing: CrestColorCountControlsMetrics.spacing) {
                arrangeMenu
                shuffleButton
                    .accessibilityIdentifier("app-icon-custom-popover-shuffle")
            }
            // As even as the popover's other controls under its wheel.
            .buttonStyle(
                CrestChromeButtonStyle(controlSize: CrestColorPopoverMetrics.control, showsRestingFill: true))
        }
    }

    /// A random icon, beside the well and in its popover.
    private var shuffleButton: some View {
        Button("Shuffle", systemImage: "shuffle") {
            let icon = BrowserMacCustomAppIcon.shuffled()
            linksColors = icon.harmony != nil
            wear(icon)
        }
        .labelStyle(.iconOnly)
        .help("Shuffle")
    }

    /// The harmonies that arrange the lower banners around the top one, the
    /// one that last did checked.
    private var arrangeMenu: some View {
        Menu {
            Group {
                ForEach(BrowserMacAppIconHarmony.all) { harmony in
                    Toggle(
                        isOn: Binding(
                            get: { customIcon.harmony == harmony },
                            set: { _ in
                                linksColors = true
                                wear(customIcon.arranged(by: harmony))
                            })
                    ) {
                        Label(String(localized: harmony.title), systemImage: harmony.systemImage)
                    }
                }
            }
            // A switch style from around the well has no form in a menu,
            // which would show the toggles disabled; a menu checks the chosen
            // one itself.
            .toggleStyle(.automatic)
            .crestMenuActionLabelStyle()
        } label: {
            Label("Arrange colors", systemImage: "paintpalette")
                .labelStyle(.iconOnly)
        }
        .menuIndicator(.hidden)
        .help("Arrange colors")
        .accessibilityIdentifier("app-icon-custom-harmony")
    }

    /// Whether every icon follows the system's appearance or keeps to its
    /// light or dark artwork.
    private var appearancePicker: some View {
        CrestSettingRow("Appearance", setting: appearanceResettable) {
            Picker(
                "Appearance",
                selection: Binding(get: { appearance }, set: { BrowserMacDockTile.shared.keep($0) })
            ) {
                ForEach(BrowserAppearanceMode.all, id: \.self) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
            .accessibilityIdentifier("app-icon-appearance")
        }
    }

    // MARK: - Actions - Icons

    /// The custom icon in `fill`'s colors, as the Dock would show it.
    private func iconPreview(_ fill: CrestColorFill) -> Image {
        Image(nsImage: customIcon.recolored(fill.colors).image(for: iconColorScheme))
    }

    /// The icon `name` names as the Dock shows it: Crest's own for an empty
    /// name, and Crest's own banners for the custom icon before a person
    /// picked any colors.
    private func icon(named name: String) -> NSImage {
        if let image = BrowserMacAppIconAssets.image(
            named: name, in: .main, defaults: BrowserMacDockTile.shared.defaults)
        {
            return image
        }
        if name.isEmpty { return BrowserMacAppIconAssets.defaultIcon(in: .main) }
        guard name == BrowserMacCustomAppIcon.name else { return NSImage() }
        return BrowserMacCustomAppIcon.starting.image(for: iconColorScheme)
    }

    private func iconChoice(name: String, title: LocalizedStringResource) -> some View {
        CrestSelectableCard(isSelected: selectedName == name, accessibilityLabel: Text(title), density: .compact) {
            select(name)
        } content: {
            VStack(spacing: 6) {
                // The icons are drawn many times the size the choice shows
                // them, which only high-quality scaling keeps smooth.
                Image(nsImage: icon(named: name))
                    .resizable().interpolation(.high).scaledToFit()
                    .id(appearanceRevision)
                    .id(appearanceName)
                    .frame(width: 58, height: 58)
                    .clipShape(.rect(cornerRadius: Self.iconCornerRadius))
                Text(title).font(.caption).foregroundStyle(.primary)
            }
        }
        .accessibilityIdentifier("app-icon-" + (name.isEmpty ? "default" : name))
    }

    // MARK: - Actions - Choosing

    /// Wears the icon `name` names, or says in the window that it couldn't.
    /// The custom icon starts from Crest's own banners when none are kept or
    /// what is kept can't be read.
    private func select(_ name: String) {
        if name == BrowserMacCustomAppIcon.name {
            if BrowserMacCustomAppIcon.decoded(from: storedCustomIcon) == nil {
                BrowserMacCustomAppIcon.starting.store(in: BrowserMacDockTile.shared.defaults)
            }
            followCustomHarmony()
        }
        report(BrowserMacDockTile.shared.select(name))
    }

    /// Links the custom icon's banners when a harmony arranged them, and
    /// unlinks shuffled ones or Crest's own, which each stand on their own.
    private func followCustomHarmony() {
        linksColors = customIcon.harmony != nil
    }

    /// Wears the custom icon in `icon`'s colors, or says in the window that
    /// it couldn't.
    private func wear(_ icon: BrowserMacCustomAppIcon) {
        report(BrowserMacDockTile.shared.wear(icon))
    }

    /// Says in the window that the icon couldn't change, unless it did.
    private func report(_ changed: Bool) {
        guard !changed else { return }
        BrowserNoticeCenter.shared.post(.failure(String(localized: "Couldn’t change app icon")))
    }
}
