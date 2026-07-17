import XCTest

final class EdgePasteboardLaunchTests: XCTestCase {
    @MainActor
    func testApplicationLaunches() {
        let application = XCUIApplication()
        application.launchEnvironment["EDGE_PASTEBOARD_UI_TEST"] = "1"
        application.launch()

        let launched = application.wait(for: .runningForeground, timeout: 5)
            || application.state == .runningBackground
        XCTAssertTrue(launched, "EdgePasteboard should remain running after launch")
        application.terminate()
    }

    @MainActor
    func testSingleClickSelectsCardWithoutClosingPanel() {
        let application = XCUIApplication()
        application.launchEnvironment["EDGE_PASTEBOARD_UI_TEST"] = "1"
        application.launchEnvironment["EDGE_PASTEBOARD_UI_TEST_CARD_INTERACTION"] = "1"
        application.launch()

        let panel = application.windows["clipboard-panel"]
        XCTAssertTrue(panel.waitForExistence(timeout: 5))

        let firstCard = panel.otherElements["clipboard-card-1"]
        let secondCard = panel.otherElements["clipboard-card-2"]
        XCTAssertTrue(firstCard.waitForExistence(timeout: 3))
        XCTAssertTrue(secondCard.waitForExistence(timeout: 3))
        XCTAssertTrue(firstCard.isSelected)

        secondCard.click()

        XCTAssertTrue(panel.exists, "Single-clicking a card must keep the panel visible")
        XCTAssertTrue(secondCard.isSelected, "Single-clicking a card must select it")
        XCTAssertFalse(firstCard.isSelected)
        application.terminate()
    }
}
