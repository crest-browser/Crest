import Foundation
import Synchronization

/// Downloads the lists the core schedules, using the validators the core
/// provides, and reports each result. It sends no cookies or credentials,
/// follows only HTTPS redirects and stops oversized downloads.
@MainActor
final class BrowserFilterListUpdater {
    // MARK: - Types

    /// Receives response chunks directly via `URLSessionDataDelegate` instead
    /// of iterating `AsyncBytes` one byte at a time, while enforcing HTTPS-only
    /// redirects and stopping immediately when a body grows past `maximumBytes`.
    private final class BoundedDownload: NSObject, URLSessionDataDelegate, @unchecked Sendable {
        enum Outcome: Sendable {
            case fetched(Data, entityTag: String?, lastModified: String?)
            case notModified
            case tooLarge
            case failed
        }

        private struct State {
            var response: HTTPURLResponse?
            var data = Data()
            var finished = false
            var continuation: CheckedContinuation<Outcome, Never>?
        }

        private let maximumBytes: Int
        private let state = Mutex(State())

        init(maximumBytes: Int) {
            self.maximumBytes = maximumBytes
        }

        func run(_ request: URLRequest, in session: URLSession) async -> Outcome {
            let task = session.dataTask(with: request)
            task.delegate = self
            return await withTaskCancellationHandler {
                await withCheckedContinuation { continuation in
                    let shouldStart = state.withLock { current -> Bool in
                        if current.finished { return false }
                        current.continuation = continuation
                        return true
                    }
                    if shouldStart {
                        task.resume()
                    } else {
                        continuation.resume(returning: .failed)
                    }
                }
            } onCancel: {
                task.cancel()
            }
        }

        private func finish(_ outcome: Outcome, task: URLSessionTask? = nil) {
            let continuation = state.withLock { current -> CheckedContinuation<Outcome, Never>? in
                guard !current.finished else { return nil }
                current.finished = true
                current.data = Data()
                let pending = current.continuation
                current.continuation = nil
                return pending
            }
            if continuation != nil {
                task?.cancel()
                continuation?.resume(returning: outcome)
            }
        }

        func urlSession(
            _ session: URLSession,
            task: URLSessionTask,
            willPerformHTTPRedirection response: HTTPURLResponse,
            newRequest request: URLRequest,
            completionHandler: @escaping @Sendable (URLRequest?) -> Void
        ) {
            completionHandler(request.url?.webScheme?.isSecure == true ? request : nil)
        }

        func urlSession(
            _ session: URLSession,
            dataTask: URLSessionDataTask,
            didReceive response: URLResponse,
            completionHandler: @escaping @Sendable (URLSession.ResponseDisposition) -> Void
        ) {
            guard let http = response as? HTTPURLResponse else {
                completionHandler(.cancel)
                finish(.failed)
                return
            }
            if http.statusCode == 304 {
                completionHandler(.cancel)
                finish(.notModified)
                return
            }
            guard http.statusCode == 200 else {
                completionHandler(.cancel)
                finish(.failed)
                return
            }
            if http.expectedContentLength > maximumBytes {
                completionHandler(.cancel)
                finish(.tooLarge)
                return
            }
            let capacity = Int(min(max(http.expectedContentLength, 64 * 1024), Int64(maximumBytes)))
            state.withLock { current in
                current.response = http
                current.data.reserveCapacity(capacity)
            }
            completionHandler(.allow)
        }

        func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive chunk: Data) {
            let exceeded = state.withLock { current -> Bool in
                guard !current.finished else { return false }
                if current.data.count + chunk.count > maximumBytes {
                    return true
                }
                current.data.append(chunk)
                return false
            }
            if exceeded {
                finish(.tooLarge, task: dataTask)
            }
        }

        func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: (any Error)?) {
            if error != nil {
                finish(.failed)
                return
            }
            let result = state.withLock { current -> (Outcome, CheckedContinuation<Outcome, Never>?)? in
                guard !current.finished else { return nil }
                current.finished = true
                let continuation = current.continuation
                current.continuation = nil
                let payload = current.data
                current.data = Data()
                let entityTag = current.response?.value(forHTTPHeaderField: "ETag")
                let lastModified = current.response?.value(forHTTPHeaderField: "Last-Modified")
                return (.fetched(payload, entityTag: entityTag, lastModified: lastModified), continuation)
            }
            result?.1?.resume(returning: result!.0)
        }
    }

    // MARK: - Static Variables

    /// How long a list's server may go silent before the update gives up.
    private static let requestTimeout: TimeInterval = 60
    /// The most a list may hold, as the core keeps it.
    nonisolated private static let maximumBytes = CapacityLimits.current.filterListBytes

    // MARK: - Variables

    private let core: CrestCore
    /// A launch with current copies needs no network session.
    private lazy var session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieAcceptPolicy = .never
        configuration.httpShouldSetCookies = false
        configuration.urlCredentialStorage = nil
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.timeoutIntervalForRequest = Self.requestTimeout
        return URLSession(configuration: configuration)
    }()
    private var schedule: Task<Void, Never>?
    private var isChecking = false
    /// Whether a check came in while one ran.
    private var checksAgain = false

    // MARK: - Initializers

    init(core: CrestCore) {
        self.core = core
    }

    // MARK: - Actions - Scheduling

    /// Follows the schedule without claiming any of the downloads.
    func start() {
        guard schedule == nil else { return }
        core.follow(NextFilterCheck(), owner: self) { [weak self] in
            Task { @MainActor [weak self] in await self?.check() }
        }
        schedule = Task { [weak self] in await self?.check() }
    }

    /// Downloads each list due now, one at a time, and checks for work
    /// that came due while downloading before sleeping again.
    func check() async {
        guard !isChecking else {
            checksAgain = true
            return
        }
        isChecking = true
        defer { isChecking = false }
        var delay = FilterList.checkIntervalMilliseconds
        repeat {
            checksAgain = false
            guard let next = try? core.query(NextFilterCheck()) else { break }
            delay = next.delayMilliseconds
            guard next.dueCount > 0 else { break }
            for fetch in (try? core.query(DueFilterDownloads())) ?? [] {
                await download(fetch)
            }
        } while checksAgain

        guard schedule != nil else { return }
        schedule?.cancel()
        schedule = Task { [weak self, delay] in
            do {
                try await Task.sleep(for: .milliseconds(delay))
            } catch {
                return
            }
            await self?.check()
        }
    }

    // MARK: - Actions - Downloading

    private func download(_ fetch: FilterDownload) async {
        _ = try? core.send(await Self.outcome(of: fetch, in: session))
    }

    /// What the download of `fetch` brought, as the intent that tells the
    /// core. The body is accumulated in chunks off the main actor and stopped
    /// immediately if it grows past `maximumBytes`.
    nonisolated private static func outcome(of fetch: FilterDownload, in session: URLSession) async -> any Intent {
        guard let url = URL(string: fetch.url) else { return FilterDownloadFailed(id: fetch.id) }
        var request = URLRequest(url: url)
        if let entityTag = fetch.entityTag { request.setValue(entityTag, forHTTPHeaderField: "If-None-Match") }
        if let lastModified = fetch.lastModified {
            request.setValue(lastModified, forHTTPHeaderField: "If-Modified-Since")
        }
        let download = BoundedDownload(maximumBytes: maximumBytes)
        switch await download.run(request, in: session) {
        case .notModified:
            return FilterDownloadNotModified(id: fetch.id)
        case .tooLarge:
            return FilterDownloadTooLarge(id: fetch.id)
        case .failed:
            return FilterDownloadFailed(id: fetch.id)
        case .fetched(let data, let entityTag, let lastModified):
            guard let text = String(data: data, encoding: .utf8) else { return FilterDownloadFailed(id: fetch.id) }
            return FilterDownloadFetched(
                id: fetch.id, text: text,
                entityTag: entityTag,
                lastModified: lastModified)
        }
    }
}
