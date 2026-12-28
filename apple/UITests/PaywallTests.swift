import StoreKitTest
import XCTest

/// Buys Pro in the real app from Apple's local test store: no card, no Apple ID, nothing charged.
/// The plans come from the .storekit file, so keep its price and trial the same as App Store Connect.
/// Needs a signed build (CODE_SIGN_IDENTITY=-) on iOS 26.2: from 26.3 to 26.5 the simulator ignores test stores outside Xcode.
@MainActor
final class PaywallTests: XCTestCase {
    // The app's own words and the way to its Get Pro button. The rest is the same in every app.
    private let proName = "Keyrate Pro", plans = "Keyrate", yearly = "com.nulljosh.keyrate.pro.yearly"

    /// A fresh launch, on the screen with the Get Pro button.
    private func openPro() { launch(["-openTab", "settings"]) }

    private var store: SKTestSession!
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
        store = try SKTestSession(configurationFileNamed: plans)
        store.resetToDefaultState()
        store.clearTransactions()
        store.disableDialogs = true
    }

    /// Locked, plans, buy, unlocked, still unlocked after a restart, locked again once the plan runs out.
    /// The "paywall" picture is also the App Review image.
    func testBuyUnlocksAndExpiryLocks() throws {
        openPro()
        waitFor("Get \(proName)")
        app.buttons["get-pro"].firstMatch.tap()
        let screen = waitFor("14.99")
        sleep(5)   // the plans fade in, and a sheet in the wrong place closes itself
        picture("paywall")
        for (what, pattern) in [("title", proName), ("yearly price", "14\\.99"), ("monthly price", "[^0-9]1\\.99"), ("3-day trial", "(3|three)[ -]?days?"), ("restore", "restore")] {
            XCTAssertNotNil(screen.range(of: pattern, options: [.regularExpression, .caseInsensitive]), "\(what) missing from: \(screen)")
        }
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Try It Free'")).firstMatch.tap()
        waitFor("You have \(proName)")
        picture("bought")
        XCTAssertEqual(store.allTransactions().map(\.productIdentifier), [yearly])

        openPro()
        waitFor("You have \(proName)")
        openHeatMap()
        waitFor("Keys you miss most: e")
        picture("heat map")

        try store.expireSubscription(productIdentifier: yearly)
        openPro()
        waitFor("Get \(proName)")
        picture("expired")
        openHeatMap()
        let locked = waitFor("is part of \(proName)")
        XCTAssertFalse(locked.contains("Keys you miss most"), "the heat map shows without Pro: \(locked)")
    }

    /// The Progress tab with one missed key saved, so there is a heat map to show or lock.
    private func openHeatMap() { launch(["-openTab", "progress", "-misses", "e:5"]) }

    /// Drill opens the plans; the other modes don't.
    func testDrillAsksForPro() {
        launch(["-shot", "typing"])
        let menu = app.buttons.matching(NSPredicate(format: "identifier == 'mode' OR label == '25 words'")).firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 60), "no mode menu")
        menu.tap()
        let drill = app.buttons["Drill"].firstMatch
        XCTAssertTrue(drill.waitForExistence(timeout: 30), "no Drill in the menu")
        drill.tap()
        waitFor("Drill: 25 words")
    }

    /// The iPhone walk: typing lands as typed (autocorrect would make "teh" into "the"), a run survives turning the
    /// phone, and VoiceOver gets the words left and the mode that is on.
    func testTypingRotationAndVoiceOver() throws {
        launch(["-shot", "typing"])
        waitFor("Words to type")
        XCTAssertTrue(labels(in: try app.snapshot()).contains("25 words"), "VoiceOver is not told which mode is on")
        picture("keyboard")
        try typeWrongWord()

        XCUIDevice.shared.orientation = .landscapeLeft
        sleep(3)
        picture("landscape")
        let frame = try app.snapshot().frame
        XCTAssertGreaterThan(frame.width, frame.height, "the app did not turn")
        try typeWrongWord()
    }

    override func tearDown() async throws { XCUIDevice.shared.orientation = .portrait }

    /// Types "teh " into the run: the field keeps it as typed, and the words read out move on by one.
    private func typeWrongWord() throws {
        let typed = try value("Type the words shown"), left = try value("Words to type")
        app.typeText("teh ")
        // A slow simulator delivers the keys late, so wait for them instead of looking once.
        let end = Date().addingTimeInterval(30)
        repeat { sleep(2) } while try value("Type the words shown") != typed + "teh " && Date() < end
        XCTAssertEqual(try value("Type the words shown"), typed + "teh ")
        XCTAssertEqual(try value("Words to type"), left.split(separator: " ").dropFirst().joined(separator: " "))
    }

    private func value(_ label: String) throws -> String {
        try XCTUnwrap(find(label).value as? String, "\(label) has no value")
    }

    private func find(_ label: String) throws -> XCUIElementSnapshot {
        func search(_ element: XCUIElementSnapshot) -> XCUIElementSnapshot? {
            if element.label == label { return element }
            for child in element.children { if let hit = search(child) { return hit } }
            return nil
        }
        return try XCTUnwrap(search(app.snapshot()), "\(label) is not on the screen")
    }

    private func launch(_ arguments: [String]) {
        app.terminate()
        app.launchArguments = arguments
        app.launch()
    }

    /// One whole snapshot every few seconds: a live query times out on a slow CI simulator.
    @discardableResult
    private func waitFor(_ text: String, file: StaticString = #filePath, line: UInt = #line) -> String {
        var screen = ""
        for _ in 0..<15 {
            sleep(3)
            if let now = try? app.snapshot() { screen = labels(in: now).joined(separator: " | ") }
            if screen.contains(text) { return screen }
        }
        picture("missing")
        XCTFail("\(text) missing from: \(screen)", file: file, line: line)
        return screen
    }

    private func picture(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func labels(in element: XCUIElementSnapshot) -> [String] {
        (element.label.isEmpty ? [] : [element.label]) + element.children.flatMap { labels(in: $0) }
    }
}
