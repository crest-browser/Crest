import SwiftUI

/// The layout editor's bar, floating over the page: the presets, the gallery
/// of pieces to add, undo and redo, the default layout, and Done.
struct BrowserLayoutEditorBar: View {
    // MARK: - Variables

    let model: BrowserRootModel
    let session: BrowserLayoutEditorSession

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showsGallery = false

    private var isReadOnly: Bool { session.shown?.isReadOnly ?? true }

    // MARK: - Actions - Presentation

    var body: some View {
        VStack(spacing: 10) {
            if let message = session.message {
                Text(message)
                    .font(.callout)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .crestGlass(in: Capsule())
                    .transition(.scale(scale: CrestMotion.entranceScale).combined(with: .opacity))
            }
            HStack(spacing: 6) {
                presets
                addButton
                Divider().frame(height: 20)
                glyph("Undo", systemImage: "arrow.uturn.backward", isEnabled: session.canUndo, action: session.undo)
                    .keyboardShortcut("z", modifiers: .command)
                glyph("Redo", systemImage: "arrow.uturn.forward", isEnabled: session.canRedo, action: session.redo)
                    .keyboardShortcut("z", modifiers: [.command, .shift])
                Divider().frame(height: 20)
                Button {
                    session.reset()
                } label: {
                    Label("Default Layout", systemImage: "arrow.counterclockwise")
                        .padding(.horizontal, 10)
                }
                .buttonStyle(CrestChromeButtonStyle(controlSize: nil))
                .disabled(session.shown?.isCustomized != true || isReadOnly)
                Button {
                    model.chrome.closeLayoutEditor()
                } label: {
                    Text("Done")
                        .fontWeight(.semibold)
                        .padding(.horizontal, 14)
                }
                .buttonStyle(CrestChromeButtonStyle(controlSize: nil, showsRestingFill: true))
                .keyboardShortcut(.defaultAction)
            }
            .labelStyle(.titleAndIcon)
            .frame(height: 40)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .crestGlass(in: Capsule())
        }
        .animation(CrestMotion.collection.unlessReducingMotion(reduceMotion), value: session.message)
    }

    private var presets: some View {
        Menu {
            Group {
                ForEach(LayoutPreset.all, id: \.tag) { preset in
                    Button {
                        session.apply(preset)
                    } label: {
                        Label(String(localized: preset.title), systemImage: preset.symbol)
                    }
                }
            }
            .crestMenuActionLabelStyle()
        } label: {
            Label("Presets", systemImage: "rectangle.3.group")
                .padding(.horizontal, 10)
        }
        .menuStyle(.button)
        .menuIndicator(.visible)
        .buttonStyle(CrestChromeButtonStyle(controlSize: nil))
        .fixedSize()
        .disabled(isReadOnly)
    }

    private var addButton: some View {
        Button {
            showsGallery.toggle()
        } label: {
            Label("Add", systemImage: "plus")
                .padding(.horizontal, 10)
        }
        .buttonStyle(CrestChromeButtonStyle(controlSize: nil, isSelected: showsGallery))
        .disabled(isReadOnly)
        .crestPopover(isPresented: $showsGallery, arrowEdge: .top) {
            BrowserLayoutEditorGallery(session: session) { showsGallery = false }
        }
    }

    private func glyph(
        _ title: LocalizedStringResource, systemImage: String, isEnabled: Bool, action: @escaping () -> Void
    ) -> some View {
        Button(String(localized: title), systemImage: systemImage, action: action)
            .labelStyle(.iconOnly)
            .buttonStyle(CrestChromeButtonStyle())
            .help(Text(title))
            .disabled(!isEnabled || isReadOnly)
    }
}
