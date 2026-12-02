import XCTest

@testable import Crest

@MainActor
final class BrowserHostedWebNotificationAuthorizationTests: XCTestCase {
    // MARK: - Actions - Asking the system

    /// An extension's notification has no page prompt behind it, so the first
    /// one asks a system that has not decided, and later ones find it decided.
    func testNotificationThatAsksPromptsAnUndecidedSystemOnceThenShows() async {
        let center = TestHostedWebNotificationCenter(authorization: .notDetermined, answer: .authorized)

        var shown: [Bool] = []
        for identifier in ["one", "two"] {
            shown.append(
                await center.show(
                    Self.delivery(identifier), askingSystem: true, while: { true }, eventHandler: { _ in }))
        }

        XCTAssertEqual(shown, [true, true])
        XCTAssertEqual(center.deliveries.map(\.identifier), ["one", "two"])
        XCTAssertEqual(center.requestCount, 1)
    }

    /// A page's notification never asks: only the page's own permission
    /// request, which a person's gesture starts, may ask the system.
    func testNotificationThatDoesNotAskLeavesAnUndecidedSystemAlone() async {
        let center = TestHostedWebNotificationCenter(authorization: .notDetermined, answer: .authorized)

        let shown = await center.show(Self.delivery("one"), while: { true }, eventHandler: { _ in })

        XCTAssertFalse(shown)
        XCTAssertTrue(center.deliveries.isEmpty)
        XCTAssertEqual(center.requestCount, 0)
    }

    /// The person's answer lasts for all of Crest, so a notification taken
    /// down while the system reports where it stands must not go on to ask.
    func testNotificationTakenDownWhileTheSystemAnswersDoesNotAsk() async {
        let center = TestHostedWebNotificationCenter(authorization: .notDetermined, answer: .authorized)
        var isPosted = true
        center.whenRead = { isPosted = false }

        let shown = await center.show(
            Self.delivery("one"), askingSystem: true, while: { isPosted }, eventHandler: { _ in })

        XCTAssertFalse(shown)
        XCTAssertTrue(center.deliveries.isEmpty)
        XCTAssertEqual(center.requestCount, 0)
    }

    // MARK: - Actions - Fixtures

    private static func delivery(_ identifier: String) -> BrowserHostedWebNotificationDelivery {
        BrowserHostedWebNotificationDelivery(
            identifier: identifier, title: "Review requested", body: "A pull request asks for your review.",
            origin: SiteOrigin(scheme: "chrome-extension", host: "abcdefghijklmnopabcdefghijklmnop", port: 0),
            isSilent: false)
    }
}

/// A system notification center that answers `answer` when asked, and counts
/// how often it is.
@MainActor
private final class TestHostedWebNotificationCenter: BrowserHostedWebNotificationCentering {
    // MARK: - Variables

    private(set) var deliveries: [BrowserHostedWebNotificationDelivery] = []
    private(set) var requestCount = 0
    /// Runs each time the center reports where the system stands.
    var whenRead: (@MainActor () -> Void)?
    private var authorization: BrowserSystemAuthorization
    private let answer: BrowserSystemAuthorization

    // MARK: - Initializers

    init(authorization: BrowserSystemAuthorization, answer: BrowserSystemAuthorization) {
        self.authorization = authorization
        self.answer = answer
    }

    // MARK: - Actions - Centering

    func currentAuthorization() async -> BrowserSystemAuthorization {
        whenRead?()
        return authorization
    }

    func requestAuthorization() async -> BrowserSystemAuthorization {
        requestCount += 1
        authorization = answer
        return authorization
    }

    func add(
        _ delivery: BrowserHostedWebNotificationDelivery,
        eventHandler: @escaping @MainActor (BrowserHostedWebNotificationEvent) -> Void
    ) async throws {
        deliveries.append(delivery)
    }

    func remove(identifier: String) async {
        deliveries.removeAll { $0.identifier == identifier }
    }
}
