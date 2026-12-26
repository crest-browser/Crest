import SwiftUI

/// The popover a saved or pinned tab's menu opens to type the address the
/// tab belongs to, from the row, tile or chip that shows the tab. Return
/// keeps what was typed, and Escape or a click away leaves the address as it
/// was.
struct BrowserSavedAddressEditPopover: ViewModifier {
    // MARK: - Types

    /// The tab a menu asked to edit, and the saved address it had then.
    struct Request: Equatable {
        let tabID: UUID
        let address: String
    }

    // MARK: - Variables

    /// The tab the view shows. A request for another, as a row a list
    /// handed to the next tab still holds, opens nothing here.
    let tabID: UUID
    /// What a menu asked to edit, or nil while the popover is closed.
    @Binding var request: Request?
    /// The edge the popover's arrow takes on the Mac, as the icon picker of
    /// the same row, tile or chip does.
    var macArrowEdge: Edge = .trailing
    let save: (String) -> Void

    /// Elsewhere the system fits the popover on whichever side has room.
    private var arrowEdge: Edge? {
        #if os(macOS)
            macArrowEdge
        #else
            nil
        #endif
    }

    private var isPresented: Binding<Bool> {
        Binding(
            get: { request?.tabID == tabID },
            set: { if !$0 { request = nil } }
        )
    }

    // MARK: - Actions - Presentation

    func body(content: Content) -> some View {
        content
            .crestPopover(isPresented: isPresented, arrowEdge: arrowEdge) {
                if let request, request.tabID == tabID {
                    BrowserSavedAddressField(address: request.address, save: save) { self.request = nil }
                        .presentationCompactAdaptation(.popover)
                }
            }
            .onChange(of: tabID) { request = nil }
    }
}

/// The titled field the popover takes the address in.
private struct BrowserSavedAddressField: View {
    // MARK: - Static Variables

    private static let width: CGFloat = 320

    // MARK: - Variables

    let address: String
    let save: (String) -> Void
    let close: () -> Void

    @State private var draft: String
    @FocusState private var isFocused: Bool

    // MARK: - Initializers

    init(address: String, save: @escaping (String) -> Void, close: @escaping () -> Void) {
        self.address = address
        self.save = save
        self.close = close
        _draft = State(initialValue: address)
    }

    // MARK: - Actions - Presentation

    var body: some View {
        VStack(alignment: .leading, spacing: CrestSpacing.small) {
            Text("Saved URL")
                .font(.subheadline.weight(.semibold))
            TextField("URL", text: $draft)
                .textFieldStyle(.plain)
                .autocorrectionDisabled()
                #if os(iOS)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                #endif
                .focused($isFocused)
                .crestFieldSurface(isFocused: isFocused)
                .accessibilityIdentifier("saved-address-field")
                .onSubmit {
                    if draft != address { save(draft) }
                    close()
                }
                .onKeyPress(.escape) {
                    close()
                    return .handled
                }
        }
        .frame(width: Self.width)
        .padding(CrestSpacing.medium)
        .onAppear {
            // The field joins the popover's window on the next pass, which
            // is when it can take the focus.
            Task { @MainActor in isFocused = true }
        }
    }
}

#if DEBUG
    #Preview("Component") {
        BrowserSavedAddressField(address: "https://meet.google.com/new", save: { _ in }, close: {})
    }
#endif
