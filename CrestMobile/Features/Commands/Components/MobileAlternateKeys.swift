import SwiftUI

/// The other chords a command answers to, such as the arrows for Back. A menu
/// item holds one chord, and an item for each other one would list the same
/// command twice, so the window answers to those itself, drawing nothing.
struct MobileAlternateKeys: View {
    // MARK: - Types

    private struct Chord: Identifiable {
        let command: BrowserCommand
        let keys: BrowserShortcut

        var id: BrowserShortcut { keys }
    }

    // MARK: - Variables

    let shortcuts: BrowserShortcutStore
    let commands: MobileCommandActions

    private var chords: [Chord] {
        ShortcutMenu.all.flatMap { $0.groups.joined() }.flatMap { command in
            shortcuts.alternates(for: command).map { Chord(command: command, keys: $0) }
        }
    }

    var body: some View {
        ZStack {
            ForEach(chords) { chord in
                if let reading = commands.reading(of: chord.command) {
                    Button(reading.menuTitle) { commands.perform(chord.command) }
                        .keyboardShortcut(chord.keys.keyboardShortcut)
                        .disabled(!reading.answersKeys)
                }
            }
        }
        // A hidden view doesn't answer keys, but a clear one does.
        .opacity(0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
