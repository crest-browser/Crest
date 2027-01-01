import Darwin
import Foundation

/// Frames the messages from one descriptor, keeping any unfinished line
/// for the next read.
struct AgentLineReader {
    // MARK: - Static Variables

    private static let maximumLineLength = 8 << 20

    // MARK: - Variables

    private let input: Int32
    private var pending = Data()
    private var buffer = [UInt8](repeating: 0, count: 64 * 1024)

    var isAtMessageBoundary: Bool { pending.isEmpty }

    // MARK: - Initializers

    init(input: Int32) {
        self.input = input
    }

    // MARK: - Actions - Reading

    func waitForInput() -> Bool {
        var descriptor = pollfd(fd: input, events: Int16(POLLIN), revents: 0)
        while poll(&descriptor, 1, -1) < 0 {
            if errno != EINTR { return false }
        }
        return descriptor.revents & Int16(POLLIN) != 0
    }

    mutating func readLines() -> [Data]? {
        var count: Int
        repeat {
            count = read(input, &buffer, buffer.count)
        } while count < 0 && errno == EINTR
        guard count > 0 else { return nil }
        pending.append(contentsOf: buffer[0..<count])
        var lines: [Data] = []
        while let newline = pending.firstIndex(of: 0x0A) {
            let line = pending[pending.startIndex..<newline]
            pending.removeSubrange(pending.startIndex...newline)
            if !line.isEmpty { lines.append(Data(line)) }
        }
        return pending.count > Self.maximumLineLength ? nil : lines
    }
}
