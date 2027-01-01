import Foundation

extension BrowserDefaultBrowserController {
    var pageStatus: DefaultBrowserStatusPage {
        DefaultBrowserStatusPage(
            display: DefaultBrowserDisplay(reading: reading, request: request), detail: message, isChecking: isWorking)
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
