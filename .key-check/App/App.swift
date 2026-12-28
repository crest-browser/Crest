import SwiftUI
import WebKit

@Observable @MainActor final class Log { static let shared = Log(); var hits: [String] = []; @ObservationIgnored var menu = ""; @ObservationIgnored var validated = 0; func hit(_ s: String) { hits.append(s) } }

final class Delegate: UIResponder, UIApplicationDelegate {
    // H: a hidden item in the main menu. D: key commands on the delegate.
    override func buildMenu(with builder: any UIMenuBuilder) {
        super.buildMenu(with: builder)
        if builder.system == .main, let file = builder.menu(for: .file) { Log.shared.menu = dump(file, 0) }
        guard builder.system == .main else { return }
        builder.remove(menu: .close); builder.remove(menu: UIMenu.Identifier("com.apple.menu.open"))
        let left = UIKeyCommand(title: "HL", action: #selector(k(_:)), input: UIKeyCommand.inputLeftArrow, modifierFlags: .command, propertyList: "HL", attributes: .hidden)
        let right = UIKeyCommand(title: "HR", action: #selector(k(_:)), input: UIKeyCommand.inputRightArrow, modifierFlags: .command, propertyList: "HR", attributes: .hidden)
        let bracket = UIKeyCommand(title: "HB", action: #selector(k(_:)), input: "[", modifierFlags: [.command, .shift], propertyList: "HB", attributes: .hidden)
        let off = UIKeyCommand(title: "OFF", action: #selector(k(_:)), input: "p", modifierFlags: [.command, .shift], propertyList: "OFF", attributes: .hidden)
        builder.insertChild(UIMenu(title: "", options: .displayInline, children: [left, right, bracket, off]), atEndOfMenu: .view)
        let command = UIKeyCommand(title: "H", action: #selector(h), input: "h", modifierFlags: [.command, .shift], attributes: .hidden)
        builder.insertChild(UIMenu(title: "", options: .displayInline, children: [command]), atEndOfMenu: .view)
    }
    override var keyCommands: [UIKeyCommand]? { [UIKeyCommand(title: "D", action: #selector(d), input: "d", modifierFlags: [.command, .shift])] }
    private var arrow: UIKeyCommand {
        let c = UIKeyCommand(title: "DR", action: #selector(dr), input: UIKeyCommand.inputRightArrow, modifierFlags: .command); c.wantsPriorityOverSystemBehavior = true; return c
    }
    private func dump(_ e: UIMenuElement, _ d: Int) -> String {
        if let m = e as? UIMenu { return "{\(m.identifier.rawValue) \(m.title): " + m.children.map { dump($0, d + 1) }.joined(separator: " / ") + "}" }
        if let c = e as? UICommand { return "\(c.title) [\(c.action)]" }
        return "\(type(of: e)) \(e.title)"
    }
    @objc func k(_ c: UICommand) { Log.shared.hit(c.propertyList as? String ?? "?") }
    override func validate(_ command: UICommand) {
        super.validate(command)
        if command.propertyList as? String == "OFF" { command.attributes = [.hidden, .disabled]; Log.shared.validated += 1 }
    }
    @objc func h() { Log.shared.hit("H") }
    @objc func d() { Log.shared.hit("D") }
    @objc func dr() { Log.shared.hit("DR") }
}

struct Web: UIViewRepresentable {
    func makeUIView(context: Context) -> WKWebView { let v = WKWebView(); v.loadHTMLString("<h1>Page</h1><p>words</p><input value='field in page'>", baseURL: nil); return v }
    func updateUIView(_ v: WKWebView, context: Context) {}
}

struct Key: View { let name: String; let key: KeyEquivalent; var modifiers: EventModifiers = [.command, .shift]
    var body: some View { Button(name) { Log.shared.hit(name) }.keyboardShortcut(key, modifiers: modifiers) } }

struct Root: View {
    @State private var text = ""
    var body: some View {
        VStack {
            Text(Log.shared.hits.joined(separator: ",") + ";").accessibilityIdentifier("log")
            Button("Dump") { UIMenuSystem.main.setNeedsRebuild(); Task { try? await Task.sleep(for: .seconds(1)); Log.shared.hit(Log.shared.menu + " validated \(Log.shared.validated)") } }
            TextField("Field", text: $text).accessibilityIdentifier("field")
            Web().accessibilityIdentifier("web")
        }
        // A: as in Crest. LA: Crest's arrow. BR: Crest's bracket.
        .background { ZStack { Key(name: "A", key: "a"); Key(name: "Z", key: "z") }
            .opacity(0).allowsHitTesting(false).accessibilityHidden(true) }
        .background { Key(name: "B", key: "b").opacity(0).accessibilityHidden(true) }
        .background { Key(name: "C", key: "c").opacity(0).allowsHitTesting(false) }
        .background { Key(name: "E", key: "e").opacity(0) }
        .background { Key(name: "F", key: "f").opacity(0.011).allowsHitTesting(false).accessibilityHidden(true) }
        .background { Key(name: "G", key: "g").buttonStyle(.plain).foregroundStyle(.clear).accessibilityHidden(true) }
        .background { Key(name: "J", key: "j").buttonStyle(.plain).foregroundStyle(.clear).allowsHitTesting(false).accessibilityHidden(true) }
    }
}

@main struct Keys: App {
    @UIApplicationDelegateAdaptor(Delegate.self) var delegate
    var body: some Scene {
        WindowGroup { Root() }.commands {
            CommandGroup(replacing: .newItem) { Button("My New") {} }
            CommandGroup(replacing: .saveItem) {}
            CommandGroup(replacing: .printItem) {}
            CommandMenu("Mine") { Key(name: "M", key: "m"); Key(name: "MU", key: .upArrow, modifiers: .command); Key(name: "N", key: "n").hidden(); Key(name: "O", key: "o").opacity(0) }
        }
    }
}
