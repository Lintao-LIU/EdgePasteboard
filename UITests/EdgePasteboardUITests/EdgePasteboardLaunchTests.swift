import XCTest

final class EdgePasteboardLaunchTests: XCTestCase {
    @MainActor
    func testApplicationLaunchesInDemoMode() {
        let application = XCUIApplication()
        application.launchEnvironment["EDGE_PASTEBOARD_DEMO"] = "1"
        application.launch()

        let launched = application.wait(for: .runningForeground, timeout: 5)
            || application.state == .runningBackground
        XCTAssertTrue(launched, "EdgePasteboard should remain running after launch")
        application.terminate()
    }
}
