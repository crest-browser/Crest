import SwiftUI

struct BrowserUtilitySearchToolbar: View {
    // MARK: - Static Variables

    private static let crestSize: CGFloat = 16
    private static let crestLockSize: CGFloat = 4
    /// A Space's search is the address field it stands in for, to the point.
    private static let fieldMetrics = BrowserSidebarAddressFieldMetrics.pointer

    // MARK: - Variables

    let surface: BrowserUtilitySurface
    @Binding var searchText: String
    let morphNamespace: Namespace.ID
    /// The identity the toolbar shares with the address field it stands in
    /// for.
    let morph: BrowserCommandSurfaceMorph
    /// The Space the search names and leads with the crest of, or nil for a
    /// search that leads with the magnifier.
    var space: BrowserSpaceIdentity? = nil
    var focusRequest = 0
    var consumeFocusRequest: @MainActor (Int, BrowserUtilitySurface) -> Bool = { _, _ in false }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var isSearchFocused: Bool
    @State private var isMounted = false
    @State private var hasGrownCrest = false
    /// How wide a Space's search is for its prompt, once measured.
    @State private var promptWidth: CGFloat?

    var body: some View {
        HStack(spacing: 6) {
            // As tall as the address field it stands in for.
            let field =
                searchField
                .onChange(of: focusRequest) { focusSearchIfRequested() }
                .onAppear {
                    isMounted = true
                    focusSearchIfRequested()
                }
                .onDisappear { isMounted = false }

            #if os(macOS)
                field
            #else
                field
                    .matchedGeometryEffect(
                        id: morph,
                        in: morphNamespace,
                        properties: .frame,
                        anchor: .center,
                        isSource: true
                    )
            #endif

        }
        .accessibilityElement(children: .contain)
    }

    /// The search: in a Space's Library, the address field it takes the
    /// place of, in that field's band, gutters and type, led by the Space's
    /// crest where the field shows its lock and ending with the list's own
    /// controls where it shows the site's; elsewhere, the design system's
    /// search field.
    @ViewBuilder
    private var searchField: some View {
        if let space {
            let metrics = Self.fieldMetrics
            HStack(spacing: metrics.contentSpacing) {
                // The crest grows in as the search takes the address field's
                // place.
                BrowserSpaceSymbolArtwork(identity: space, size: Self.crestSize, lockSize: Self.crestLockSize)
                    .scaleEffect(hasGrownCrest ? 1 : CrestMotion.entranceScale)
                    .frame(width: metrics.leadingGlyphSlot, height: metrics.leadingGlyphSlot)
                    .onAppear {
                        withAnimation(CrestMotion.spaceSwipe.unlessReducingMotion(reduceMotion)) {
                            hasGrownCrest = true
                        }
                    }
                    .accessibilityHidden(true)
                TextField(prompt, text: $searchText, prompt: Text(verbatim: fittedPrompt))
                    .textFieldStyle(.plain)
                    .font(.callout)
                    // Centred as the address is, on the field rather than
                    // between its controls.
                    .multilineTextAlignment(.center)
                    .onGeometryChange(for: CGFloat.self) {
                        $0.size.width
                    } action: {
                        promptWidth = $0
                    }
                    .labelsHidden()
                    .accessibilityLabel(prompt)
                    .focused($isSearchFocused)
                if !searchText.isEmpty {
                    BrowserSidebarAddressClearButton(text: $searchText, font: metrics.clearControlFont)
                } else {
                    Color.clear.frame(width: metrics.leadingGlyphSlot, height: metrics.leadingGlyphSlot)
                }
            }
            .browserAddressFieldSurface(
                metrics: metrics, progress: 0, isLoading: false, isEditing: isSearchFocused,
                branding: space.branding)
        } else {
            CrestSearchField(
                text: $searchText, isFocused: $isSearchFocused, height: BrowserChromeLayout.addressHeight
            ) {
                TextField(prompt, text: $searchText)
            }
        }
    }

    private var prompt: String {
        guard let space else { return String(localized: surface.searchPrompt) }
        return surface.searchPrompt(in: space.name)
    }

    /// The prompt as the field has room for it, ending with an ellipsis when
    /// the Space's name makes it too long. A Mac field cuts its prompt partway
    /// through a letter, and a truncation mode would also keep the text typed
    /// into it from scrolling.
    private var fittedPrompt: String {
        #if os(macOS)
            guard let promptWidth else { return prompt }
            let font = NSFont.preferredFont(forTextStyle: .callout)
            func fits(_ line: String) -> Bool {
                (line as NSString).size(withAttributes: [.font: font]).width <= promptWidth
            }
            guard !fits(prompt) else { return prompt }
            var kept = prompt
            while !kept.isEmpty {
                kept.removeLast()
                let line = kept.trimmingCharacters(in: .whitespaces) + "…"
                if fits(line) { return line }
            }
        #endif
        return prompt
    }

    /// Only a mounted field may consume pending input; acknowledgement prevents replay on a later mount.
    private func focusSearchIfRequested() {
        guard isMounted, consumeFocusRequest(focusRequest, surface) else { return }
        isSearchFocused = true
    }
}

#if DEBUG
    #Preview("Search") {
        @Previewable @State var query = ""
        @Previewable @Namespace var namespace
        BrowserUtilitySearchToolbar(
            surface: .history, searchText: $query, morphNamespace: namespace,
            morph: .utilitySearch(spaceID: SessionState.Seed.preview.spaces[0].id)
        )
        .padding().frame(width: 360)
    }
#endif
