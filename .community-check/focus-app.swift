// A small app of its own, with no Crest code, that asks which way of focusing a
// text field works in a popover opened from a held row's menu.
import SwiftUI
import UIKit

let variant = ProcessInfo.processInfo.environment["VARIANT"] ?? "A"
let started = Date()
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

@main struct FocusApp: App {
    var body: some Scene { WindowGroup { Row() } }
}

struct Row: View {
    @State private var opens = false
    @State private var isBusy = false
    var body: some View {
        VStack {
            Text("Row").frame(width: 200, height: 60).background(.gray.opacity(0.3))
                .contextMenu {
                    if variant == "P" { Button("Open") { opens = true } } else {
                        Menu("Edit") { Button("Open") { say("menu"); opens = true } }
                    }
                }
                .popover(isPresented: $opens) {
                    if ["H", "I", "X"].contains(variant) {
                        Field(close: { opens = false }).presentationBackground { Color.white }.preferredColorScheme(.light)
                            .presentationCompactAdaptation(.popover)
                    } else {
                        Field(close: { opens = false }).presentationCompactAdaptation(.popover)
                    }
                }
            Button("Plain") { say("plain"); opens = true }.frame(height: 60)
        }
        .preferredColorScheme(variant == "I" ? .dark : nil)
        .task { while true { let r = responder(); if r != last { last = r; say("responder \(r)") }; try? await Task.sleep(for: .milliseconds(50)) } }
    }
    @State private var last = ""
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
            if ["A", "K", "H", "I", "P", "X"].contains(variant) { Task { @MainActor in isFocused = true } }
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
        if variant == "X" {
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
