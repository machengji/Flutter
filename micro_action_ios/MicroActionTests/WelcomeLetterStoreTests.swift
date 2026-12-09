import XCTest
@testable import MicroActionApp

final class WelcomeLetterStoreTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!
    private var store: WelcomeLetterStore!

    override func setUp() {
        super.setUp()
        suiteName = "WelcomeLetterStoreTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        store = WelcomeLetterStore(defaults: defaults)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        store = nil
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    func testInitialStateShouldPresentOnLaunch() {
        XCTAssertFalse(store.hasSeenLetter)
        XCTAssertTrue(store.shouldPresentOnLaunch())
    }

    func testMarkAsSeenPersistsAndSuppressesFutureLaunches() {
        store.markAsSeen()

        XCTAssertTrue(store.hasSeenLetter)
        XCTAssertFalse(store.shouldPresentOnLaunch())

        let reloaded = WelcomeLetterStore(defaults: defaults)
        XCTAssertTrue(reloaded.hasSeenLetter)
        XCTAssertFalse(reloaded.shouldPresentOnLaunch())
    }

    func testMarkAsSeenIsIdempotent() {
        store.markAsSeen()
        store.markAsSeen()

        XCTAssertTrue(store.hasSeenLetter)
        XCTAssertFalse(store.shouldPresentOnLaunch())
    }
}
