import Darwin
import Foundation

/// Newline-delimited messages over one file descriptor: the agent's standard
/// streams or the socket to Crest. Each descriptor has one reader.
/// Writes go out whole, one at a time.
final class AgentLineChannel: @unchecked Sendable {
    // MARK: - Variables

    private let input: Int32
    private let output: Int32
    private let writing = NSLock()

    // MARK: - Initializers

    init(input: Int32, output: Int32) {
        self.input = input
        self.output = output
    }

    // MARK: - Actions - Reading

    /// The lines that arrive, until the other end closes or a line grows too
    /// long.
    func lines() -> AsyncStream<Data> {
        let input = input
        return AsyncStream { continuation in
            Thread.detachNewThread {
                var reader = AgentLineReader(input: input)
                while let lines = reader.readLines() {
                    for line in lines { continuation.yield(line) }
                }
                continuation.finish()
            }
        }
    }

    /// Wait for input before checking for an update. At a message boundary
    /// all unread bytes still belong to the pipe and survive exec.
    @MainActor func serve(_ endpoint: AgentHelperEndpoint) async {
        var reader = AgentLineReader(input: input)
        await endpoint.resumeSession()
        while reader.waitForInput() {
            if reader.isAtMessageBoundary { await endpoint.checkForUpdate() }
            guard let lines = reader.readLines() else { return }
            for line in lines { await endpoint.receive(line) }
        }
    }

    // MARK: - Actions - Writing

    /// Writes `line` and a newline; false once the other end is gone.
    @discardableResult
    func send(_ line: Data) -> Bool {
        writing.lock()
        defer { writing.unlock() }
        var message = line
        message.append(0x0A)
        return message.withUnsafeBytes { bytes in
            var offset = 0
            while offset < bytes.count {
                let written = write(output, bytes.baseAddress! + offset, bytes.count - offset)
                if written < 0, errno == EINTR { continue }
                guard written > 0 else { return false }
                offset += written
            }
            return true
        }
    }

    /// Sends nothing more: the other end reads the end of what arrived,
    /// while its lines still arrive here.
    func stopSending() {
        _ = shutdown(output, SHUT_WR)
    }

    func close() {
        Darwin.close(input)
        if output != input { Darwin.close(output) }
    }
}
