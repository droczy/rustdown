import XCTest

final class SmokeTests: XCTestCase {
  override func setUp() {
    continueAfterFailure = false
  }

  @MainActor
  func testTheAppStartsAndQuitsFromItsMenu() {
    let app = XCUIApplication()
    app.launch()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))

    app.menuBars.menuBarItems["rustdown"].click()
    app.menuBars.menuItems["Quit rustdown"].click()

    XCTAssertTrue(app.wait(for: .notRunning, timeout: 10))
  }

  @MainActor
  func testTheAppStartsAndQuitsOnCommandQ() {
    let app = XCUIApplication()
    app.launch()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))

    app.typeKey("q", modifierFlags: .command)

    XCTAssertTrue(app.wait(for: .notRunning, timeout: 10))
  }
}
