// A small app of its own, with no Crest code, that asks which way of focusing a
// text field works in a popover opened from a held row's menu.
import SwiftUI
import UIKit

let variant = ProcessInfo.processInfo.environment["VARIANT"] ?? "A"
let started = Date()
/// Variants named in small letters add these to X, each letter one piece:
/// s a value for the focused scene, m a menu with a preview card, g the
/// row's accessibility grouping, r content that depends on a request,
/// l the row in a scrolling lazy list, d a dark presenter, e an empty
/// presented sheet beside it, b the popover on a background view.
let parts = variant.lowercased() == variant ? Set(variant) : []
let like = parts.isEmpty ? variant : "X"
struct Runs { let run: () -> Void }
extension FocusedValues { @Entry var commands: Runs? }
@MainActor func say(_ text: String) {
    let line = String(format: "%.2f %@ %@\n", Date().timeIntervalSince(started), variant, text)
    let url = URL.documentsDirectory.appending(path: "log.txt")
    let old = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
    try? (old + line).write(to: url, atomically: true, encoding: .utf8)
}
@MainActor func responder() -> String {
    func find(_ view: UIView) -> UIView? {
        if view.isFirstResponder { return view }
        for child in view.subviews { if let found = find(child) { return found } }
        return nil
    }
    for scene in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }) {
        for window in scene.windows { if let found = find(window) { return "\(type(of: found))" } }
    }
    return "none"
}

final class Delegate: UIResponder, UIApplicationDelegate {
    override func buildMenu(with builder: any UIMenuBuilder) {
        super.buildMenu(with: builder)
        guard builder.system == .main else { return }
        let item = UIKeyCommand(title: "Go", action: #selector(go), input: UIKeyCommand.inputRightArrow, modifierFlags: .command, attributes: .hidden)
        builder.insertChild(UIMenu(options: .displayInline, children: [item]), atEndOfMenu: .view)
    }
    @objc func go() {}
}
struct Menus: SwiftUI.Commands {
    @FocusedValue(\.commands) private var commands
    var body: some SwiftUI.Commands { CommandMenu("Crest") { Button("Run") { commands?.run() }.keyboardShortcut("j").disabled(commands == nil) } }
}
struct Request: Codable, Hashable { var id = UUID() }

@main struct FocusApp: App {
    @UIApplicationDelegateAdaptor private var delegate: Delegate
    var body: some Scene {
        WindowGroup(for: Request.self) { $request in Row() } defaultValue: { Request() }.commands { Menus() }
    }
}

struct Row: View {
    @State private var request: String?
    @State private var last = ""
    @State private var sheet = false
    @State private var taps = 0
    var body: some View {
        list
            .preferredColorScheme(variant == "I" || parts.contains("d") ? .dark : nil)
            .when(parts.contains("s")) { $0.focusedSceneValue(\.commands, Runs { taps += 1 }) }
            .when(parts.contains("e")) { $0.sheet(isPresented: $sheet) { Text("Sheet") } }
            .task { while true { let r = responder(); if r != last { last = r; say("responder \(r)") }; try? await Task.sleep(for: .milliseconds(50)) } }
    }
    @ViewBuilder var list: some View {
        if parts.contains("l") {
            ScrollView { LazyVStack { Color.clear.frame(height: 380); row; plain; ForEach(0..<20) { Text("Item \($0)") } } }
        } else { VStack { row; plain } }
    }
    var plain: some View { Button("Plain") { say("plain"); request = "start" }.frame(height: 60) }
    var shown: Binding<Bool> { Binding(get: { request != nil }, set: { if !$0 { request = nil } }) }
    @ViewBuilder var items: some View {
        if variant == "P" { Button("Open") { request = "start" } } else {
            Menu("Edit") { Button("Open") { say("menu"); request = "start" } }
        }
    }
    @ViewBuilder var held: some View {
        let label = Text("Row").frame(width: 200, height: 60).background(.gray.opacity(0.3))
            .when(parts.contains("g")) { $0.accessibilityElement(children: .contain) }
        if parts.contains("m") {
            label.contextMenu { items } preview: { Text("Card").frame(width: 320, height: 200) }
        } else { label.contextMenu { items } }
    }
    @ViewBuilder var row: some View {
        if parts.contains("b") { held.background { Color.clear.popover(isPresented: shown) { shownField } } }
        else { held.popover(isPresented: shown) { shownField } }
    }
    @ViewBuilder var shownField: some View {
        let field = Field(close: { request = nil })
        if parts.contains("r") {
            Group { if let request, !request.isEmpty { field.presentationCompactAdaptation(.popover) } }
                .presentationBackground { Color.white }.preferredColorScheme(.light)
        } else if ["H", "I", "X"].contains(like) {
            field.presentationBackground { Color.white }.preferredColorScheme(.light).presentationCompactAdaptation(.popover)
        } else { field.presentationCompactAdaptation(.popover) }
    }
}

extension View {
    @ViewBuilder func when(_ on: Bool, @ViewBuilder _ change: (Self) -> some View) -> some View {
        if on { change(self) } else { self }
    }
}

struct Field: View {
    let close: () -> Void
    @State private var draft = "start"
    @FocusState private var isFocused: Bool
    var body: some View {
        VStack {
            Text(isFocused ? "focused" : "not focused")
            input
        }
        .frame(width: 260).padding()
        .onChange(of: isFocused) { say("isFocused \(isFocused)") }
        .onChange(of: draft) { say("draft \(draft)") }
        .onAppear {
            say("appear")
            if ["A", "K", "H", "I", "P", "X"].contains(like) { Task { @MainActor in isFocused = true } }
            if variant == "N" { isFocused = true }
        }
        .task {
            if variant == "T" { isFocused = true }
            if variant == "L" { for _ in 0..<30 where !isFocused { isFocused = true; try? await Task.sleep(for: .milliseconds(100)) } }
            if variant == "W" { try? await Task.sleep(for: .milliseconds(1500)); isFocused = true }
        }
    }
    @ViewBuilder var input: some View {
        let field = TextField("URL", text: $draft).textFieldStyle(.plain).keyboardType(.URL).focused($isFocused)
        if like == "X" {
            TextField("URL", text: $draft).textFieldStyle(.plain).autocorrectionDisabled().keyboardType(.URL)
                .textInputAutocapitalization(.never).focused($isFocused)
                .padding(.horizontal, 10).frame(minHeight: 36).background(.gray.opacity(0.2), in: .rect(cornerRadius: 9))
                .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(.blue, lineWidth: 3).opacity(isFocused ? 1 : 0).allowsHitTesting(false) }
                .animation(.easeOut(duration: 0.15), value: isFocused)
                .onSubmit { say("submit") }.onKeyPress(.escape) { close(); return .handled }
        } else if variant == "K" { field } else if variant == "D" { field.defaultFocus($isFocused, true) } else {
            field.onSubmit { say("submit") }.onKeyPress(.escape) { close(); return .handled }
        }
    }
}
