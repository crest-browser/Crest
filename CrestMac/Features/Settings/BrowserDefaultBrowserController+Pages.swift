import Foundation

extension BrowserDefaultBrowserController {
    func encode(into writer: inout WireWriter) {
        DefaultBrowserDisplay(reading: reading, request: request).encode(into: &writer)
        writer.writeString(message ?? "")
        writer.writeBool(isWorking)
    }

    func respond(to message: BrowserInternalPage.Message, data: Data) throws {
        guard data.isEmpty, !isWorking else { throw WireError.malformed("Unavailable default browser action") }
        switch message {
        case .check: refreshStatus()
        case .request: request?.visit(with: self)
        default: throw WireError.malformed("Unavailable default browser action")
        }
    }
}
