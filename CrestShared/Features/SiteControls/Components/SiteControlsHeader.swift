import SwiftUI

/// Who the page is: its icon, its site in Crest's display face with a lock
/// tinted by the connection, which opens Connection, its title under that,
/// and the Space it is in, whose chip opens the page in another of the
/// window's Spaces. A page with no site shows its title alone. Left-handed
/// layout mirrors it: the Space's chip on the left, and the page's site and
/// icon at the right edge.
struct SiteControlsHeader: View {
    let model: SiteControlsModel

    @Environment(\.siteControlsMetrics) private var metrics
    @Environment(\.layoutDirection) private var layoutDirection

    var body: some View {
        HStack(spacing: CrestSpacing.medium) {
            if swapsForLeftHand {
                spaceChip
                siteLines
                icon
            } else {
                icon
                siteLines
                spaceChip
            }
        }
        .frame(minHeight: metrics.faviconSize)
    }

    /// The page's site and its title under it, or the title alone.
    private var siteLines: some View {
        VStack(alignment: swapsForLeftHand ? .trailing : .leading, spacing: 2) {
            if let host = model.host {
                hostButton(host)
                if model.title != host {
                    Text(verbatim: model.title)
                        .font(metrics.detailFont)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            } else {
                Text(verbatim: model.title)
                    .font(metrics.titleFont)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        }
        .frame(maxWidth: .infinity, alignment: swapsForLeftHand ? .trailing : .leading)
    }

    @ViewBuilder
    private var spaceChip: some View {
        if let space = model.platform.space {
            SiteControlsSpaceChip(model: model, space: space)
        }
    }

    /// Whether Left-handed layout puts the Space's chip on the left.
    private var swapsForLeftHand: Bool {
        BrowserLeftHandedArea.spacePicker.isSwapped(in: layoutDirection)
    }

    @ViewBuilder
    private var icon: some View {
        Group {
            if let tab = model.platform.tab {
                TabStateFaviconView(
                    tab: tab, favicons: model.core.state.favicons, profileID: model.page.profileID,
                    size: metrics.faviconSize * 0.56)
            } else {
                Image(systemName: "globe")
                    .font(.system(size: metrics.faviconSize * 0.46, weight: .medium))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: metrics.faviconSize, height: metrics.faviconSize)
        .siteControlsCard()
        .accessibilityHidden(true)
    }

    /// The site, which opens Connection: its lock, its host in the display
    /// face, and a chevron.
    private func hostButton(_ host: String) -> some View {
        Button {
            model.open(.connection)
        } label: {
            HStack(spacing: CrestSpacing.extraSmall + 1) {
                Image(systemName: model.security.isSecure ? "lock.fill" : "lock.open.fill")
                    .font(.system(size: metrics.glyphSize * 0.7, weight: .semibold))
                    .foregroundStyle(model.security.isSecure ? Color.secondary : CrestColor.danger)
                Text(verbatim: host)
                    .font(metrics.titleFont)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                CrestFormDisclosureChevron()
                    .scaleEffect(0.85)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("\(model.connectionTitle), \(host)"))
        .accessibilityHint("Shows the connection")
        .accessibilityIdentifier("site-controls-connection")
        .help(Text(verbatim: model.connectionTitle))
    }
}

/// The page's Space, as a chip that opens a menu of the window's other
/// Spaces, grouped as the window groups them, to open the page in as a
/// Quick Window there for the same site under another account.
private struct SiteControlsSpaceChip: View {
    let model: SiteControlsModel
    let space: SpaceModel

    @Environment(\.siteControlsMetrics) private var metrics

    var body: some View {
        let groups = model.platform.otherSpaceGroups
        let opens = model.page.live.documentURL.map { ExternalWebLink.accepts($0) } == true && !groups.isEmpty
        Menu {
            Section("Open This Page in") {
                ForEach(Array(groups.enumerated()), id: \.offset) { index, group in
                    if index > 0 { Divider() }
                    ForEach(group) { other in
                        Button {
                            model.platform.dismiss()
                            model.platform.openPage(in: other)
                        } label: {
                            BrowserSpaceIdentityLabel(space: other)
                        }
                    }
                }
            }
            .crestMenuActionLabelStyle()
        } label: {
            HStack(spacing: 5) {
                BrowserSpaceIdentityLabel(space: space, iconSize: metrics.chipHeight * 0.62)
                    .labelStyle(.titleAndIcon)
                    .lineLimit(1)
                if opens {
                    Image(systemName: "chevron.down")
                        .font(.system(size: metrics.chipHeight * 0.36, weight: .bold))
                        .foregroundStyle(.secondary)
                }
            }
            .font(metrics.detailFont.weight(.semibold))
            .padding(.leading, CrestSpacing.small - 2)
            .padding(.trailing, CrestSpacing.small + 1)
            .frame(height: metrics.chipHeight)
            .contentShape(.capsule)
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(CrestChromeButtonStyle(controlSize: nil, cornerRadius: metrics.chipHeight / 2))
        .background(CrestColor.chromeSurface, in: .capsule)
        .disabled(!opens)
        .fixedSize()
        .accessibilityLabel(Text("\(space.identity.name) Space"))
        .accessibilityHint(opens ? Text("Opens this page in another Space") : Text(verbatim: ""))
        .accessibilityIdentifier("site-control-open-in-space")
        .help(opens ? Text("Open This Page in Another Space") : Text(verbatim: space.identity.name))
    }
}
