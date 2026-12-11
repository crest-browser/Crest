import Foundation
import XCTest

@testable import Crest

@MainActor
final class BrowserLibraryButtonPlacementTests: XCTestCase {
    func testLibraryButtonLocationKeepsItsChoiceAndFallsBackToTheDefault() throws {
        let name = "crest-test-library-button-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let key = BrowserDeviceAppearanceStore.libraryButtonLocationKey

        XCTAssertEqual(BrowserDeviceAppearanceStore(defaults: defaults).libraryButtonLocation, .bottom)

        defaults.set("a-location-this-build-lacks", forKey: key)
        let store = BrowserDeviceAppearanceStore(defaults: defaults)
        XCTAssertEqual(store.libraryButtonLocation, BrowserLookAndFeelDefaults.libraryButtonLocation)

        store.libraryButtonLocation = .topBar
        XCTAssertEqual(BrowserDeviceAppearanceStore(defaults: defaults).libraryButtonLocation, .topBar)

        store.libraryButtonLocation = BrowserLookAndFeelDefaults.libraryButtonLocation
        XCTAssertEqual(BrowserDeviceAppearanceStore(defaults: defaults).libraryButtonLocation, .bottom)
    }

    func testSidebarButtonShowsUnlessTheDeviceHidesIt() throws {
        let name = "crest-test-library-button-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let key = BrowserDeviceAppearanceStore.showsSidebarButtonKey

        XCTAssertTrue(BrowserDeviceAppearanceStore(defaults: defaults).showsSidebarButton)

        defaults.set("not a flag", forKey: key)
        let store = BrowserDeviceAppearanceStore(defaults: defaults)
        XCTAssertTrue(store.showsSidebarButton)

        store.showsSidebarButton = false
        XCTAssertFalse(BrowserDeviceAppearanceStore(defaults: defaults).showsSidebarButton)

        store.showsSidebarButton = BrowserLookAndFeelDefaults.showsSidebarButton
        XCTAssertTrue(BrowserDeviceAppearanceStore(defaults: defaults).showsSidebarButton)
    }

    func testLibraryButtonOpensTheLibraryUnlessTheDeviceChoosesAView() throws {
        let name = "crest-test-library-button-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let key = BrowserDeviceAppearanceStore.libraryButtonOpensKey

        XCTAssertEqual(BrowserDeviceAppearanceStore(defaults: defaults).libraryButtonOpens, .library)

        defaults.set("a-view-this-build-lacks", forKey: key)
        let store = BrowserDeviceAppearanceStore(defaults: defaults)
        XCTAssertEqual(store.libraryButtonOpens, BrowserLookAndFeelDefaults.libraryButtonOpens)

        store.libraryButtonOpens = .downloads
        XCTAssertEqual(BrowserDeviceAppearanceStore(defaults: defaults).libraryButtonOpens, .downloads)

        store.libraryButtonOpens = BrowserLookAndFeelDefaults.libraryButtonOpens
        XCTAssertEqual(BrowserDeviceAppearanceStore(defaults: defaults).libraryButtonOpens, .library)
    }
}
