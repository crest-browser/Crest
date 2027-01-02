import Foundation

extension TabTidying {
    var canToggle: Bool { Self.isModelAvailable || isOn }

    var settingsFootnote: LocalizedStringResource {
        guard #available(macOS 26, *) else { return "Requires macOS 26 or later." }
        guard TabTidying.isModelAvailable else { return "Requires Apple Intelligence." }
        if isOn, wordTable.isDownloading {
            return "Downloading Tidy’s word list…"
        }
        if isOn, wordTable.didFail {
            return "Couldn’t download Tidy’s word list. Turn Tidy off and on to try again."
        }
        return "Sorts open tabs into Groups by topic, on this device. Turning it on downloads a 30 MB word list."
    }
}
