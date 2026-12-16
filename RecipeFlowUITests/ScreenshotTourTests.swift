//
//  ScreenshotTourTests.swift
//  RecipeFlowUITests
//

import XCTest

/// Takes the App Store screenshots in the Simulator, from sample recipes with drawn pictures.
/// It does nothing in a normal test run. To take them:
/// `TEST_RUNNER_TAKE_STORE_SCREENSHOTS=1 xcodebuild test -only-testing:RecipeFlowUITests/ScreenshotTourTests ...`
/// then export the attachments of the result bundle.
final class ScreenshotTourTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
        try XCTSkipUnless(ProcessInfo.processInfo.environment["TAKE_STORE_SCREENSHOTS"] == "1", "only when asked for")
    }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-inMemoryStore", "-seedShowcase"]
        // A folder with 1.png to 7.png for the card pictures, kept outside the project.
        if let folder = ProcessInfo.processInfo.environment["SHOWCASE_IMAGES"] {
            app.launchArguments += ["-showcaseImages", folder]
        }
        app.launch()
        return app
    }

    private func snap(_ name: String) {
        sleep(1)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    func testHomeWithTheAddThumbnailPopup() {
        let app = launch()
        XCTAssertTrue(app.buttons["addRecipeButton"].waitForExistence(timeout: 10))
        app.buttons["addRecipeButton"].tap()
        XCTAssertTrue(app.staticTexts["Add a thumbnail"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Take photo"].exists)
        snap("store-1-home")
    }

    @MainActor
    func testARecipeWithTheSectionsSheet() {
        let app = launch()
        let card = app.buttons.matching(identifier: "recipeRow").matching(NSPredicate(format: "label CONTAINS 'Earl grey'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        if !card.isHittable { app.swipeUp() }
        card.tap()
        let plus = app.buttons["addSectionButton"]
        XCTAssertTrue(plus.waitForExistence(timeout: 10))
        plus.tap()
        XCTAssertTrue(app.buttons["Source link"].waitForExistence(timeout: 8))
        snap("store-2-recipe")
    }

    @MainActor
    func testSearchWithRecentlyDeleted() {
        let app = launch()
        XCTAssertTrue(app.buttons["searchButton"].waitForExistence(timeout: 10))
        app.buttons["searchButton"].tap()
        let header = app.buttons["recentlyDeletedHeader"]
        XCTAssertTrue(header.waitForExistence(timeout: 8))
        header.tap()
        XCTAssertTrue(app.descendants(matching: .any)["restoreButton"].firstMatch.waitForExistence(timeout: 5))
        // The test scrolled to reach the heading behind the keyboard: back to the top for the picture.
        app.swipeDown()
        XCTAssertTrue(app.descendants(matching: .any)["recipeRow"].firstMatch.waitForExistence(timeout: 5))
        snap("store-3-search")
    }
}
