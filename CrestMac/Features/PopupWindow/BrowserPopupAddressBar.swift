import SwiftUI

struct BrowserPopupAddressBar: View {
    // MARK: - Variables

    let model: BrowserPopupWindowModel

    @State private var commandReadings = BrowserCommandReadingsCache()

    /// Authentication parameters stay out of the visible address and VoiceOver.
    private var address: BrowserAddressPresentation? {
        let url = model.page?.live.displayURL ?? model.initialURL
        guard
            var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        else { return nil }
        components.query = nil
        components.fragment = nil
        return components.string.map(BrowserAddressPresentation.init)
    }

    private var windowCommands: BrowserWindowCommands {
        let actions = model.commands
        return BrowserWindowCommands(actions: commandReadings.reading(for: actions), shortcuts: nil)
    }

    var body: some View {
        HStack(spacing: 6) {
            if let page = model.page {
                BrowserAddressSecurityButton(page: page, isSecure: page.live.security.isSecure)
            }
            if let address {
                BrowserOneLineAddress(presentation: address) {
                    Text(verbatim: address.domain)
                        .font(.callout.weight(.semibold))
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                .environment(\.layoutDirection, .leftToRight)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("provider-address")
            }
            Spacer(minLength: 0)
            if let siteControl = model.siteControl {
                BrowserSiteControlButton(configuration: siteControl)
                    .environment(\.browserWindowCommands, windowCommands)
            }
        }
        .padding(.horizontal, CrestSpacing.small)
        .frame(minHeight: 34)
        .background(CrestBrandTheme.surface)
    }
}
