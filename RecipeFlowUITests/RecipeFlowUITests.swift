//
//  RecipeFlowUITests.swift
//  RecipeFlowUITests
//
//  Created by Kate Kang on 10/24/26.
//

import XCTest

final class RecipeFlowUITests: XCTestCase {

    override func setUpWithError() throws {
        // In UI tests it is usually best to stop immediately when a failure occurs.
        continueAfterFailure = false
    }

    // MARK: Helpers

    private var checkedKeyboardTip = false

    /// Waits for the keyboard. The first time a keyboard opens on a fresh Simulator it shows a one-time
    /// tip about sliding to type, which covers the keyboard until "Continue" is tapped.
    private func waitForKeyboard(_ app: XCUIApplication) {
        if !checkedKeyboardTip {
            checkedKeyboardTip = true
            let continueButton = app.buttons["Continue"]
            if continueButton.waitForExistence(timeout: 2) { continueButton.tap() }
        }
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
    }

    private func snap(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Launches with no saved recipes: the tests use a store that lives only in memory.
    /// `photoText` is what a photo of each section "contains" (keys "ingredients", "steps", "notes"),
    /// since the system photo picker and the camera cannot be driven from a test.
    private func launchApp(photoText: [String: String] = [:]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-inMemoryStore", "-fakePhoto"]
        for (section, text) in photoText {
            app.launchArguments += ["-fakePhotoText.\(section)", text.replacingOccurrences(of: "\n", with: "⏎")]
        }
        app.launch()
        return app
    }

    private func titleField(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)["recipeTitle"]
    }

    /// The text field a card turns into while it is edited: "ingredients", "steps" or "notes".
    private func cardEditor(_ app: XCUIApplication, _ name: String) -> XCUIElement {
        app.descendants(matching: .any)["\(name)Editor"]
    }

    /// Ends editing a card with the check button.
    private func tapDone(_ app: XCUIApplication) {
        // The check button saves the same way as a tap outside the cards, which has a test of its own.
        app.buttons["checkButton"].tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5))
    }

    /// Puts the cursor at the end of a card's text by tapping the empty space below the last line.
    private func tapEnd(of editor: XCUIElement) {
        editor.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.95)).tap()
    }

    /// Puts the cursor at the end of the title by tapping the right end of its first line.
    private func tapEndOfTitle(_ title: XCUIElement) {
        title.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.1)).tap()
    }

    private func typeTitle(_ app: XCUIApplication, _ text: String) {
        let title = titleField(app)
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        title.tap()
        waitForKeyboard(app)
        title.typeText(text + "\n")  // Return finishes editing
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5))
    }

    /// Adds a section from the plus on the recipe screen: the plus, the section, then a photo from the
    /// library. The section opens for checking with the photo's text in it. "Ingredients", "Steps", "Notes".
    private func addSection(_ app: XCUIApplication, _ name: String) {
        // An empty recipe has the sections sheet up already; one with sections has the plus to bring it up.
        let option = app.buttons[name]
        let plus = app.buttons["addSectionButton"]
        if plus.waitForExistence(timeout: 1) { plus.tap() }
        XCTAssertTrue(option.waitForExistence(timeout: 8), "the sections sheet")
        XCTAssertTrue(option.waitForExistence(timeout: 5))
        option.tap()
        let library = app.buttons["Choose from library"]
        XCTAssertTrue(library.waitForExistence(timeout: 5))
        library.tap()
        // A library photo is cropped first, like a camera photo.
        let use = app.buttons["usePhotoButton"]
        XCTAssertTrue(use.waitForExistence(timeout: 5), "the crop screen")
        use.tap()
        // The section was open and empty from the start; the photo's text arrives a moment later.
        let editor = cardEditor(app, name.lowercased())
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        let filled = NSPredicate { _, _ in !((editor.value as? String) ?? "").isEmpty }
        XCTAssertEqual(XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: filled, object: nil)], timeout: 20), .completed, "the photo's text was added")
    }

    /// Adds a section from a photo and saves it by closing the keyboard.
    private func fill(_ app: XCUIApplication, _ name: String) {
        addSection(app, name)
        waitForKeyboard(app)
        tapDone(app)
    }

    /// Adds a recipe card from the home screen: the plus, then a picture from the library.
    private func addCard(_ app: XCUIApplication) {
        let add = app.buttons["addRecipeButton"]
        XCTAssertTrue(add.waitForExistence(timeout: 5))
        add.tap()
        let library = app.buttons["Choose from library"]
        XCTAssertTrue(library.waitForExistence(timeout: 5))
        library.tap()
        // A library picture is cropped first, like a camera photo.
        let use = app.buttons["usePhotoButton"]
        XCTAssertTrue(use.waitForExistence(timeout: 5), "the crop screen")
        use.tap()
        XCTAssertTrue(app.buttons["recipeRow"].firstMatch.waitForExistence(timeout: 5))
    }

    /// Adds a recipe card and opens it.
    private func openNewRecipe(_ app: XCUIApplication) {
        addCard(app)
        app.buttons["recipeRow"].firstMatch.tap()
        XCTAssertTrue(titleField(app).waitForExistence(timeout: 5))
    }

    /// Starts with no saved recipes, adds a card with a picture, opens it, and fills in the recipe
    /// the way a user does: the title by typing, each section from a photo.
    private func launchWithRecipe(
        title: String? = nil,
        ingredients: String? = nil,
        steps: String? = nil,
        notes: String? = nil
    ) -> XCUIApplication {
        var photoText: [String: String] = [:]
        if let ingredients { photoText["ingredients"] = ingredients }
        if let steps { photoText["steps"] = steps }
        if let notes { photoText["notes"] = notes }
        let app = launchApp(photoText: photoText)
        openNewRecipe(app)

        if let title { typeTitle(app, title) }
        if ingredients != nil { fill(app, "Ingredients") }
        if steps != nil { fill(app, "Steps") }
        if notes != nil { fill(app, "Notes") }
        return app
    }

    // MARK: Launching

    @MainActor
    func testExample() throws {
        _ = launchApp()
    }

    @MainActor
    func testLaunchPerformance() throws {
        // This measures how long it takes to launch your application.
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }

    // MARK: Adding a recipe

    @MainActor
    func testTheSplashLeavesByItselfOrAtATap() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-inMemoryStore", "-showSplash"]
        app.launch()
        let splash = app.descendants(matching: .any)["splash"].firstMatch
        XCTAssertTrue(splash.waitForNonExistence(timeout: 20), "it leaves by itself")
        XCTAssertTrue(app.buttons["addRecipeButton"].isHittable)

        app.terminate()
        app.launch()
        if splash.waitForExistence(timeout: 5) { splash.tap() }
        XCTAssertTrue(splash.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["addRecipeButton"].isHittable)
    }

    @MainActor
    func testTheEmptyHomeScreenHasJustAPlusAndItAsksForAThumbnail() throws {
        let app = launchApp()
        XCTAssertTrue(app.staticTexts["My Recipes"].exists)
        XCTAssertFalse(app.buttons["recipeRow"].exists)
        let welcome = app.staticTexts["Add your first recipe!"]
        XCTAssertTrue(welcome.waitForExistence(timeout: 5))
        XCTAssertLessThan(welcome.frame.maxY, app.buttons["addRecipeButton"].frame.minY, "above the plus")
        snap(app, "1-home")

        app.buttons["addRecipeButton"].tap()
        XCTAssertTrue(app.staticTexts["Add a thumbnail"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Choose from library"].exists)
        // Backing out adds nothing.
        app.buttons["Cancel"].tap()
        XCTAssertFalse(app.buttons["recipeRow"].exists)
    }

    @MainActor
    func testTheCropScreenHasACheckInASquareAndChooseAnotherOnOneLine() throws {
        let app = launchApp()
        app.buttons["addRecipeButton"].tap()
        XCTAssertTrue(app.buttons["Choose from library"].waitForExistence(timeout: 5))
        app.buttons["Choose from library"].tap()

        let use = app.buttons["usePhotoButton"]
        XCTAssertTrue(use.waitForExistence(timeout: 5), "the crop screen")
        XCTAssertEqual(use.frame.width, use.frame.height, accuracy: 1, "a square")
        XCTAssertFalse(app.staticTexts["Use photo"].exists, "a check, not words")
        let another = app.buttons["retakeButton"]
        XCTAssertTrue(another.exists)
        XCTAssertEqual(another.label, "Choose another")
        XCTAssertLessThan(another.frame.height, 75, "its words are on one line")
        XCTAssertGreaterThan(another.frame.width, use.frame.width * 2, "it takes the room that is left")
        sleep(1)
        snap(app, "17-crop")
        use.tap()
        XCTAssertTrue(app.buttons["recipeRow"].firstMatch.waitForExistence(timeout: 5))
    }

    @MainActor
    func testAPictureMakesACardAndTappingTheCardOpensAnEmptyRecipe() throws {
        let app = launchApp()
        addCard(app)
        XCTAssertFalse(app.staticTexts["Add your first recipe!"].exists, "the welcome goes with the first recipe")
        // Adding the picture stays on the home screen, and the plus moves after the card.
        XCTAssertFalse(titleField(app).exists)
        XCTAssertTrue(app.buttons["addRecipeButton"].exists)
        snap(app, "2-home-with-card")

        app.buttons["recipeRow"].firstMatch.tap()
        let title = titleField(app)
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertEqual(title.value as? String, "Add Title")

        // No sections yet: the sheet of the four to choose from is up, and there is no plus.
        XCTAssertTrue(app.buttons["Ingredients"].waitForExistence(timeout: 8), "the sections sheet comes up by itself")
        for heading in ["Ingredients", "Steps", "Notes", "Source link"] {
            XCTAssertTrue(app.buttons[heading].exists, "\(heading) is offered")
        }
        XCTAssertFalse(cardEditor(app, "ingredients").exists, "and no section is open")
        XCTAssertFalse(app.buttons["addSectionButton"].exists, "the sheet is shown in place of the plus")
        sleep(1)
        snap(app, "3-new-recipe")

        // Putting the sheet away brings the plus, to bring it back.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
            .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.99)))
        XCTAssertTrue(app.buttons["addSectionButton"].waitForExistence(timeout: 8), "the plus brings the sheet back")
        app.buttons["addSectionButton"].tap()
        XCTAssertTrue(app.buttons["Steps"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testEachNewPictureAddsAnotherCard() throws {
        let app = launchApp()
        addCard(app)
        addCard(app)
        XCTAssertEqual(app.buttons.matching(identifier: "recipeRow").count, 2)
    }

    @MainActor
    func testARecipeWithJustATitleIsKept() throws {
        let app = launchWithRecipe(title: "Soup")
        app.buttons["backButton"].tap()

        let row = app.buttons["recipeRow"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(row.label.contains("Soup"))
        XCTAssertTrue(row.label.contains("0 ingredients · 0 steps"))
    }

    @MainActor
    func testATitleStillBeingTypedWhenGoingBackIsKept() throws {
        let app = launchApp()
        openNewRecipe(app)
        let title = titleField(app)
        title.tap()
        waitForKeyboard(app)
        title.typeText("Soup")  // no Return, no Done
        app.buttons["backButton"].tap()

        let row = app.buttons["recipeRow"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(row.label.contains("Soup"))
    }

    @MainActor
    func testTypedCardsShowTheirContentAndTheRecipeIsListed() throws {
        let app = launchWithRecipe(
            title: "Tangzhong Bread",
            ingredients: "Tangzhong:\n40g bread flour\n200g water\n\n580g bread flour\nsalt to taste\negg wash (1 egg yolk + milk)",
            steps: "1. Mix flour with water. Stir until thick.\n2. Refrigerate for 6 hours.",
            notes: "Rest the dough overnight."
        )

        XCTAssertEqual(titleField(app).value as? String, "Tangzhong Bread")
        // Ingredients are kept as written, one line each.
        for line in ["Tangzhong:", "40g bread flour", "200g water", "580g bread flour", "salt to taste", "egg wash (1 egg yolk + milk)"] {
            XCTAssertTrue(app.staticTexts[line].exists, line)
        }
        XCTAssertTrue(app.staticTexts["Mix flour with water. Stir until thick."].exists)
        XCTAssertTrue(app.staticTexts["Refrigerate for 6 hours."].exists)
        XCTAssertEqual(app.staticTexts["noteText"].label, "Rest the dough overnight.")
        snap(app, "3-filled-recipe")

        // Back on the home screen the recipe is listed, and it opens again.
        app.buttons["backButton"].tap()
        let row = app.buttons["recipeRow"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(row.label.contains("Tangzhong Bread"))
        XCTAssertTrue(row.label.contains("6 ingredients · 2 steps"))
        snap(app, "4-home-list")
        row.tap()
        XCTAssertTrue(app.staticTexts["40g bread flour"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Refrigerate for 6 hours."].exists)
    }

    @MainActor
    func testBulletsStayInsideTheirNumberedStep() throws {
        let app = launchWithRecipe(
            ingredients: "2 cups flour",
            steps: "1. Roast the Garlic\n- Preheat: Set your oven to 375F.\n- Prep: Slice the tips off the bulbs.\n2. Brown the Meat\n- Sear: Add the beef.",
            notes: "Serve with bread."
        )

        // Only the two numbered lines are steps; the lines under them stay in the same paragraph, as written.
        XCTAssertTrue(app.staticTexts["Roast the Garlic - Preheat: Set your oven to 375F. - Prep: Slice the tips off the bulbs."].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Brown the Meat - Sear: Add the beef."].exists)
        XCTAssertEqual(app.staticTexts["noteText"].label, "Serve with bread.")
        snap(app, "5-bulleted-steps")
    }

    // MARK: The plus

    @MainActor
    func testThePlusIsHiddenWhileTheKeyboardIsUp() throws {
        let app = launchWithRecipe(ingredients: "2 cups flour\n1 cup water\n3 eggs")
        let plus = app.buttons["addSectionButton"]
        XCTAssertTrue(plus.waitForExistence(timeout: 5))

        // A section being edited.
        app.staticTexts["3 eggs"].tap()
        XCTAssertTrue(cardEditor(app, "ingredients").waitForExistence(timeout: 5))
        waitForKeyboard(app)
        XCTAssertTrue(plus.waitForNonExistence(timeout: 5))
        snap(app, "15-no-plus-while-typing")
        tapDone(app)
        XCTAssertTrue(plus.waitForExistence(timeout: 5))

        // The title being edited.
        app.descendants(matching: .any)["recipeTitle"].firstMatch.tap()
        waitForKeyboard(app)
        XCTAssertTrue(plus.waitForNonExistence(timeout: 5))
        app.typeText("\n")
        XCTAssertTrue(plus.waitForExistence(timeout: 5))
    }

    @MainActor
    func testThePlusDropsDownTheFourSections() throws {
        let app = launchWithRecipe(ingredients: "2 cups flour\n1 cup water\n3 eggs")
        app.buttons["addSectionButton"].tap()
        for option in ["Ingredients", "Steps", "Notes", "Source link"] {
            XCTAssertTrue(app.buttons[option].waitForExistence(timeout: 5), option)
        }
        sleep(1)
        snap(app, "6-plus-menu")
        // A tap on the page behind the sheet puts it away and adds nothing.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.15)).tap()
        XCTAssertTrue(app.buttons["Source link"].waitForNonExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Steps"].exists)
        // No other add buttons are left on the page.
        for old in ["addIngredientsPhotoButton", "addStepsPhotoButton", "addNotesPhotoButton", "addSourceLinkButton"] {
            XCTAssertFalse(app.buttons[old].exists, old)
        }
    }

    @MainActor
    func testSectionsKeepTheirOrderAndThePlusStaysBelowThem() throws {
        let app = launchApp(photoText: [
            "ingredients": "2 cups flour\n1 cup water",
            "steps": "1. Mix the flour and water.\n2. Bake for 20 minutes.",
            "notes": "Rest the dough overnight.",
        ])
        openNewRecipe(app)
        let plus = app.buttons["addSectionButton"]
        XCTAssertFalse(plus.exists, "an empty recipe shows the four sections, not the plus")

        // Steps first: it appears, and the plus is below it.
        fill(app, "Steps")
        XCTAssertTrue(app.staticTexts["Mix the flour and water."].waitForExistence(timeout: 5))
        XCTAssertTrue(plus.waitForExistence(timeout: 5))
        XCTAssertTrue(plus.frame.minY > app.staticTexts["Bake for 20 minutes."].frame.maxY)

        // Ingredients next: it goes above Steps, and the plus is still at the bottom.
        fill(app, "Ingredients")
        XCTAssertTrue(app.staticTexts["2 cups flour"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Ingredients"].frame.minY < app.staticTexts["Steps"].frame.minY)
        XCTAssertTrue(plus.frame.minY > app.staticTexts["Bake for 20 minutes."].frame.maxY)

        fill(app, "Notes")
        XCTAssertTrue(app.staticTexts["noteText"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Steps"].frame.minY < app.staticTexts["Notes"].frame.minY)
        XCTAssertTrue(plus.frame.minY > app.staticTexts["noteText"].frame.maxY)
        snap(app, "7-sections-in-order")
    }

    @MainActor
    func testCancellingThePhotoChoicesLeavesTheEmptySectionToTypeInto() throws {
        let app = launchWithRecipe(ingredients: "2 cups flour\n1 cup water\n3 eggs")
        app.buttons["addSectionButton"].tap()
        app.buttons["Steps"].tap()

        // The empty section is open at once, the plus is away, and the choices have no Paste text.
        XCTAssertTrue(app.buttons["Choose from library"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Add steps"].exists)
        XCTAssertFalse(app.buttons["Paste text"].exists)
        XCTAssertFalse(app.buttons["Take photo"].exists, "the Simulator has no camera")
        XCTAssertTrue(app.staticTexts["Steps"].exists, "the heading of the new section")
        XCTAssertFalse(app.buttons["addSectionButton"].exists, "the plus is hidden while the section is open")
        app.buttons["Cancel"].tap()

        // It is still there, empty, with the keyboard, to type or paste into.
        let editor = cardEditor(app, "steps")
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        waitForKeyboard(app)
        XCTAssertEqual((editor.value as? String) ?? "", "")
        editor.typeText("Mix the flour.")
        tapDone(app)
        XCTAssertTrue(app.staticTexts["Mix the flour."].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["2 cups flour"].exists, "the other section is untouched")
    }

    /// On iOS 26 the choices are a pop-up with the keyboard still in use under it. Before that they are a sheet that
    /// takes the keyboard, so there is nothing to type into while they are up.
    @MainActor
    func testTypingInTheNewSectionPutsThePhotoChoicesAway() throws {
        guard ProcessInfo.processInfo.operatingSystemVersion.majorVersion >= 26 else {
            throw XCTSkip("the choices take the keyboard before iOS 26")
        }
        let app = launchWithRecipe(ingredients: "2 cups flour")
        app.buttons["addSectionButton"].tap()
        app.buttons["Notes"].tap()
        XCTAssertTrue(app.buttons["Choose from library"].waitForExistence(timeout: 8))
        let editor = cardEditor(app, "notes")
        waitForKeyboard(app)
        editor.typeText("R")
        XCTAssertTrue(app.buttons["Choose from library"].waitForNonExistence(timeout: 5), "typing puts the choices away")
        editor.typeText("est the dough.")
        XCTAssertEqual(editor.value as? String, "Rest the dough.")
        snap(app, "20-typing-after-choices")
    }

    @MainActor
    func testAnEmptySectionLeftEmptyGoesAwayWhenSaved() throws {
        let app = launchWithRecipe(ingredients: "2 cups flour\n1 cup water\n3 eggs")
        app.buttons["addSectionButton"].tap()
        app.buttons["Notes"].tap()
        XCTAssertTrue(app.buttons["Choose from library"].waitForExistence(timeout: 5))
        app.buttons["Cancel"].tap()
        XCTAssertTrue(cardEditor(app, "notes").waitForExistence(timeout: 5))
        waitForKeyboard(app)
        tapDone(app)
        XCTAssertTrue(app.staticTexts["Notes"].waitForNonExistence(timeout: 5), "nothing was written, so no section")
        XCTAssertTrue(app.buttons["addSectionButton"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testPhotoStepsWithNoNumbersAreNumberedLineByLine() throws {
        let app = launchApp(photoText: ["steps": "✔ Bake it for 25 minutes.\n✔ Chill the cream.\n✔ Keep it in the fridge."])
        openNewRecipe(app)
        addSection(app, "Steps")
        let editor = cardEditor(app, "steps")
        XCTAssertEqual(editor.value as? String, "1. Bake it for 25 minutes.\n2. Chill the cream.\n3. Keep it in the fridge.")
        XCTAssertEqual(app.alerts.count, 0)
        tapDone(app)

        XCTAssertTrue(app.staticTexts["Keep it in the fridge."].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["3"].exists, "three steps")
        snap(app, "16-unnumbered-steps")
    }

    @MainActor
    func testReturnInTheMiddleOfAStepStartsTheNextStepThere() throws {
        let app = launchApp(photoText: ["steps": "1. Mix the flour.\n2. Bake it. Cool it."])
        openNewRecipe(app)
        fill(app, "Steps")
        app.staticTexts["Bake it. Cool it."].tap()

        let editor = cardEditor(app, "steps")
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        waitForKeyboard(app)
        // Put the cursor inside the second line, then press Return there.
        editor.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.7)).tap()
        editor.typeText("\n")
        sleep(1)

        let lines = (editor.value as? String ?? "").components(separatedBy: "\n")
        XCTAssertEqual(lines.count, 3, "the second step was split in two: \(lines)")
        XCTAssertEqual(lines.first, "1. Mix the flour.")
        XCTAssertTrue(lines.count == 3 && lines[1].count > 3 && lines[2].count > 3, "split inside the line, not at its end: \(lines)")
        XCTAssertTrue(lines.count == 3 && lines[1].hasPrefix("2. ") && lines[2].hasPrefix("3. "), "\(lines)")
        if lines.count == 3 {
            let joined = lines[1].dropFirst(3) + " " + lines[2].dropFirst(3)
            XCTAssertEqual(joined.trimmingCharacters(in: .whitespaces), "Bake it. Cool it.")
        }
        tapDone(app)

        XCTAssertTrue(app.staticTexts["3"].waitForExistence(timeout: 5), "three steps")
    }

    @MainActor
    func testReturnAtTheEndOfTheStepsMakesTheNextNumberToTypeInto() throws {
        let app = launchApp(photoText: ["steps": "1. Mix the flour.\n2. Bake it."])
        openNewRecipe(app)
        fill(app, "Steps")
        app.staticTexts["Bake it."].tap()

        let editor = cardEditor(app, "steps")
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        waitForKeyboard(app)
        tapEnd(of: editor)
        editor.typeText("\n")
        sleep(1)
        editor.typeText("Cool it.")
        XCTAssertEqual(editor.value as? String, "1. Mix the flour.\n2. Bake it.\n3. Cool it.")
    }

    @MainActor
    func testReturnInIngredientsStaysAPlainLineBreak() throws {
        let app = launchApp(photoText: ["ingredients": "2 cups flour"])
        openNewRecipe(app)
        fill(app, "Ingredients")
        app.staticTexts["2 cups flour"].tap()
        let editor = cardEditor(app, "ingredients")
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        waitForKeyboard(app)
        tapEnd(of: editor)
        editor.typeText("\nsalt")
        XCTAssertEqual(editor.value as? String, "2 cups flour\nsalt")
    }

    @MainActor
    func testTheTopBarHasNoTitleText() throws {
        let app = launchApp()
        openNewRecipe(app)
        XCTAssertEqual(app.navigationBars.staticTexts.count, 0, "just the back button")
        typeTitle(app, "Soup")
        XCTAssertEqual(app.navigationBars.staticTexts.count, 0)
        XCTAssertEqual(titleField(app).value as? String, "Soup", "the large title is the recipe title")
    }

    @MainActor
    func testTappingAStepPutsTheCursorAtTheEndOfThatStep() throws {
        guard #available(iOS 18, *) else { return }  // the cursor can only be placed from iOS 18
        let app = launchApp(photoText: ["steps": "1. Mix the flour.\n2. Bake it.\n3. Cool it."])
        openNewRecipe(app)
        fill(app, "Steps")
        app.staticTexts["Bake it."].tap()
        let editor = cardEditor(app, "steps")
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        waitForKeyboard(app)
        sleep(1)
        editor.typeText("!")
        XCTAssertEqual(editor.value as? String, "1. Mix the flour.\n2. Bake it.!\n3. Cool it.")
    }

    @MainActor
    func testEditingAStepNearTheTopOfALongListKeepsItOnScreen() throws {
        let many = (1...30).map { "\($0). Step number \($0) of the recipe." }.joined(separator: "\n")
        let app = launchApp(photoText: ["steps": many])
        openNewRecipe(app)
        fill(app, "Steps")
        // Scroll to the top, tap the first step, and type: the card must not jump to its bottom.
        app.swipeDown(velocity: .fast)
        let first = app.staticTexts["Step number 1 of the recipe."]
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        first.tap()
        let editor = cardEditor(app, "steps")
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        waitForKeyboard(app)
        sleep(1)
        editor.typeText("x")
        sleep(1)
        XCTAssertGreaterThanOrEqual(editor.frame.minY, 0, "the top of the card, where the cursor is, stays on screen")
    }

    @MainActor
    func testEditingACardShowsPlaceholderButtonsAboveTheKeyboardAndBesideTheBackButton() throws {
        let app = launchApp(photoText: ["notes": "Rest the dough overnight."])
        openNewRecipe(app)
        fill(app, "Notes")
        for id in ["undoButton", "moreButton", "checkButton", "boldButton", "italicButton",
                   "underlineButton", "highlightButton", "linkButton", "listButton"] {
            XCTAssertFalse(app.buttons[id].exists, "\(id) is only there while editing")
        }

        app.staticTexts["noteText"].tap()
        XCTAssertTrue(cardEditor(app, "notes").waitForExistence(timeout: 5))
        waitForKeyboard(app)
        XCTAssertFalse(app.buttons["undoButton"].exists, "nothing to undo yet")
        XCTAssertFalse(app.buttons["shareButton"].exists)
        XCTAssertFalse(app.buttons["strikethroughButton"].exists)
        for id in ["moreButton", "checkButton", "boldButton", "italicButton",
                   "underlineButton", "highlightButton", "linkButton", "listButton"] {
            XCTAssertTrue(app.buttons[id].waitForExistence(timeout: 5), id)
        }
        // The check is at the end of the heading of the card, near the top of the page.
        XCTAssertLessThan(app.buttons["checkButton"].frame.maxY, app.keyboards.firstMatch.frame.minY / 2)
        XCTAssertGreaterThan(app.buttons["checkButton"].frame.minX, app.frame.width * 0.7, "at its right end")
        XCTAssertGreaterThan(app.buttons["checkButton"].frame.minY, app.buttons["backButton"].frame.maxY, "below the back button, not beside it")
        XCTAssertLessThanOrEqual(app.buttons["boldButton"].frame.maxY, app.keyboards.firstMatch.frame.minY + 1)
        snap(app, "13-editing-buttons")
    }

    @MainActor
    func testUndoShowsAfterTypingAndTheCheckSavesTheCard() throws {
        let app = launchApp(photoText: ["notes": "Rest the dough."])
        openNewRecipe(app)
        fill(app, "Notes")
        app.staticTexts["noteText"].tap()
        let editor = cardEditor(app, "notes")
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        waitForKeyboard(app)
        XCTAssertFalse(app.buttons["undoButton"].exists)

        editor.typeText(" Chill well.")
        XCTAssertTrue(app.buttons["undoButton"].waitForExistence(timeout: 5))
        // Each tap undoes a stretch of typing; the button leaves when nothing is left to undo.
        var taps = 0
        while app.buttons["undoButton"].waitForExistence(timeout: 1), taps < 40 {
            let undo = app.buttons["undoButton"]
            if undo.isHittable { undo.tap() }
            taps += 1
        }
        XCTAssertFalse(app.buttons["undoButton"].exists, "everything is undone")
        XCTAssertFalse((editor.value as? String ?? "").contains("Chill"), "the typed text is gone")

        editor.typeText(" Bake.")
        XCTAssertTrue(app.buttons["checkButton"].waitForExistence(timeout: 5))
        app.buttons["checkButton"].tap()
        XCTAssertTrue(app.staticTexts["noteText"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["noteText"].label.contains("Bake."), "the check saved the card")
        XCTAssertFalse(app.buttons["checkButton"].exists)
    }

    @MainActor
    func testTappingOutsideTheCardsSavesTheCardBeingEdited() throws {
        let app = launchApp(photoText: ["notes": "Rest the dough.", "ingredients": "2 eggs"])
        openNewRecipe(app)
        fill(app, "Notes")
        fill(app, "Ingredients")

        // On the heading of the card being edited.
        app.staticTexts["noteText"].tap()
        let editor = cardEditor(app, "notes")
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        waitForKeyboard(app)
        editor.typeText(" Bake.")
        app.staticTexts["Notes"].firstMatch.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["noteText"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["noteText"].label.contains("Bake."))

        // Beside the title.
        app.staticTexts["noteText"].tap()
        XCTAssertTrue(cardEditor(app, "notes").waitForExistence(timeout: 5))
        waitForKeyboard(app)
        // Left of the title's field, in the page margin.
        let title = titleField(app)
        app.coordinate(withNormalizedOffset: CGVector(dx: 8 / app.frame.width, dy: title.frame.midY / app.frame.height)).tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5))
        XCTAssertFalse(cardEditor(app, "notes").exists)
    }

    @MainActor
    func testATapAnywhereSavesTheTitleBeingEdited() throws {
        let app = launchWithRecipe(title: "Pancakes", ingredients: "2 cups flour")
        let title = titleField(app)
        let width = app.frame.width, height = app.frame.height
        func point(_ x: CGFloat, _ y: CGFloat) -> XCUICoordinate {
            app.coordinate(withNormalizedOffset: CGVector(dx: x / width, dy: y / height))
        }
        let heading = app.staticTexts["Ingredients"].firstMatch
        let spots: [(String, XCUICoordinate)] = [
            ("the page margin on the left, beside the cards", point(6, heading.frame.maxY + 60)),
            ("the page margin on the right, beside the cards", point(width - 6, heading.frame.maxY + 60)),
            ("the gap just above the first heading", point(width / 2, heading.frame.minY - 4)),
            ("just under the title's box", point(width / 2, title.frame.maxY + 14)),
            ("the top of the page, above the title", point(width / 2, title.frame.minY - 30)),
            ("below the cards", point(width / 2, height * 0.5)),
            ("the page margin on the right, level with the title", point(width - 6, title.frame.midY)),
        ]
        for (index, spot) in spots.enumerated() {
            title.tap()
            waitForKeyboard(app)
            title.typeText("\(index)")
            spot.1.tap()
            XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5), "a tap on \(spot.0) closes the keyboard")
            XCTAssertFalse(cardEditor(app, "ingredients").exists, "and starts no other edit: \(spot.0)")
        }

        // Every edit was kept: each tap saved what had been typed (at the start, where the cursor was put).
        app.buttons["backButton"].tap()
        let row = app.buttons["recipeRow"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(row.label.contains("Pancakes"), row.label)
        for digit in 0..<spots.count { XCTAssertTrue(row.label.contains("\(digit)"), "edit \(digit) was saved: \(row.label)") }
    }

    @MainActor
    func testStepsAddedAgainContinueTheNumbers() throws {
        let app = launchApp(photoText: ["steps": "1. Mix the flour.\n2. Bake it.\n3. Cool it."])
        openNewRecipe(app)
        fill(app, "Steps")
        // The same photo again: the same three steps, numbered 4, 5 and 6.
        fill(app, "Steps")

        for number in ["1", "2", "3", "4", "5", "6"] {
            XCTAssertTrue(app.staticTexts[number].exists, "step \(number)")
        }
        XCTAssertFalse(app.staticTexts["7"].exists)
        XCTAssertEqual(app.staticTexts.matching(identifier: "stepTitle").count, 0)
        app.buttons["backButton"].tap()
        XCTAssertTrue(app.buttons["recipeRow"].firstMatch.label.contains("0 ingredients · 6 steps"))
    }

    // MARK: Filling and editing the cards in place

    @MainActor
    func testStepsTypedWithoutNumbersAreNumberedAndSaved() throws {
        let app = launchApp(photoText: [
            "ingredients": "2 cups flour\n1 cup water\n3 eggs",
            "steps": "1. Mix the flour and water.\n2. Bake for 20 minutes.",
        ])
        openNewRecipe(app)
        fill(app, "Ingredients")
        addSection(app, "Steps")
        let editor = cardEditor(app, "steps")
        waitForKeyboard(app)

        editor.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 80))
        editor.typeText("Mix the flour and water.")
        editor.typeText("\n")  // Return numbers both lines
        sleep(1)
        editor.typeText("Bake for 20 minutes.")
        XCTAssertEqual(editor.value as? String, "1. Mix the flour and water.\n2. Bake for 20 minutes.")
        snap(app, "7-typing-steps-in-the-card")
        tapDone(app)

        XCTAssertTrue(app.staticTexts["Mix the flour and water."].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Bake for 20 minutes."].exists)
        XCTAssertTrue(app.buttons["addSectionButton"].exists, "the plus stays, to add more")
        XCTAssertTrue(app.staticTexts["3 eggs"].exists, "the ingredients are untouched")

        app.buttons["backButton"].tap()
        let row = app.buttons["recipeRow"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(row.label.contains("3 ingredients · 2 steps"))
    }

    @MainActor
    func testTappingTheStepsEditsThemInPlaceAndOnlyTheStepsAreSaved() throws {
        let app = launchWithRecipe(steps: "1. Mix the flour and water.\n2. Bake for 20 minutes.")
        XCTAssertTrue(app.staticTexts["Mix the flour and water."].waitForExistence(timeout: 5))
        app.staticTexts["Mix the flour and water."].tap()

        let editor = cardEditor(app, "steps")
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        let current = editor.value as? String ?? ""
        XCTAssertTrue(current.contains("1. Mix the flour and water"))
        XCTAssertTrue(current.contains("2. Bake for 20 minutes"))

        // Add a step, with a line under it that belongs to it.
        tapEnd(of: editor)
        editor.typeText("\n")  // Return starts step 3 by itself
        sleep(1)  // the cursor is placed a moment after the line break
        editor.typeText("Cool on a rack.")
        snap(app, "8-editing-steps-in-place")
        tapDone(app)

        XCTAssertTrue(app.staticTexts["Cool on a rack."].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Mix the flour and water."].exists)
        XCTAssertFalse(app.staticTexts["Ingredients"].exists, "only the steps were saved")
    }

    @MainActor
    func testIngredientsFromAPhotoNeedNoHeading() throws {
        let app = launchApp(photoText: [
            "ingredients": "salt\n2 cups flour",
            "steps": "1. Mix the flour and water.\n2. Bake for 20 minutes.",
        ])
        openNewRecipe(app)
        fill(app, "Steps")
        // No "Ingredients" heading is needed in the text, and a line with no amount counts.
        addSection(app, "Ingredients")
        // Ingredients are saved as written.
        tapDone(app)

        XCTAssertTrue(app.staticTexts["2 cups flour"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["salt"].exists)
        XCTAssertTrue(app.staticTexts["Bake for 20 minutes."].exists, "the steps are untouched")
    }

    @MainActor
    func testClearingACardEmptiesItAgain() throws {
        let app = launchWithRecipe(title: "Pancakes", ingredients: "2 cups flour\n1 cup water\n3 eggs")
        XCTAssertTrue(app.staticTexts["2 cups flour"].waitForExistence(timeout: 5))
        app.staticTexts["2 cups flour"].tap()

        let editor = cardEditor(app, "ingredients")
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        waitForKeyboard(app)
        tapEnd(of: editor)
        // "2 cups flour" + "1 cup water" + "3 eggs" and two line breaks: 31 characters.
        editor.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 31))
        tapDone(app)

        XCTAssertTrue(app.descendants(matching: .any)["ingredientsSection"].waitForNonExistence(timeout: 5), "an emptied section goes away")
        XCTAssertTrue(app.buttons["Notes"].waitForExistence(timeout: 5), "the four sections are offered again")
        app.buttons["backButton"].tap()
        let row = app.buttons["recipeRow"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(row.label.contains("Pancakes"))
        XCTAssertTrue(row.label.contains("0 ingredients · 0 steps"))
    }

    @MainActor
    func testOneLineWithNoNumberIsSavedAsAStep() throws {
        let app = launchWithRecipe(steps: "1. Mix the flour and water.\n2. Bake for 20 minutes.")
        XCTAssertTrue(app.staticTexts["Mix the flour and water."].waitForExistence(timeout: 5))
        app.staticTexts["Mix the flour and water."].tap()

        let editor = cardEditor(app, "steps")
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        waitForKeyboard(app)
        tapEnd(of: editor)
        // "1. Mix the flour and water." + "2. Bake for 20 minutes." and a line break: 51 characters.
        editor.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 51))
        editor.typeText("Mix it")
        tapDone(app)

        XCTAssertTrue(app.staticTexts["Mix it"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Bake for 20 minutes."].exists)
        app.buttons["backButton"].tap()
        let row = app.buttons["recipeRow"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(row.label.contains("0 ingredients · 1 step"))
    }

    @MainActor
    func testTappingAnotherCardSavesTheOneBeingEdited() throws {
        let app = launchApp(photoText: [
            "ingredients": "2 cups flour\n1 cup water\n3 eggs",
            "steps": "1. Mix the flour and water.\n2. Bake for 20 minutes.",
        ])
        openNewRecipe(app)
        fill(app, "Ingredients")
        addSection(app, "Steps")
        XCTAssertTrue(cardEditor(app, "steps").exists)

        // No closing the keyboard: tap the ingredients card straight away.
        app.staticTexts["2 cups flour"].tap()
        XCTAssertTrue(cardEditor(app, "ingredients").waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Mix the flour and water."].waitForExistence(timeout: 5), "the steps were saved")
        XCTAssertFalse(cardEditor(app, "steps").exists)
    }

    @MainActor
    func testNotesFromAPhotoAreEditedInPlace() throws {
        let app = launchApp(photoText: ["notes": "Rest the dough overnight."])
        openNewRecipe(app)
        fill(app, "Notes")

        // The note is kept as written.
        let card = app.staticTexts["noteText"]
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        XCTAssertEqual(card.label, "Rest the dough overnight.")

        // Tap the note to edit it, and add a line.
        card.tap()
        let edit = cardEditor(app, "notes")
        XCTAssertTrue(edit.waitForExistence(timeout: 5))
        XCTAssertTrue((edit.value as? String ?? "").contains("Rest the dough overnight."))
        tapEnd(of: edit)
        edit.typeText("\nServe warm.")
        tapDone(app)

        let both = app.staticTexts["noteText"]
        XCTAssertTrue(both.waitForExistence(timeout: 5))
        XCTAssertTrue(both.label.contains("Rest the dough overnight."))
        XCTAssertTrue(both.label.contains("Serve warm."))
        snap(app, "9-notes-edited-in-place")
    }

    // MARK: The title

    @MainActor
    func testTheTitleIsEditedByTappingItAndReturnSavesIt() throws {
        let app = launchWithRecipe(title: "Toast", ingredients: "2 slices bread\n1 tbsp butter", steps: "1. Toast it.\n2. Butter it.")
        let title = titleField(app)
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertEqual(title.value as? String, "Toast")
        // No edit icon: the title is the only thing to tap, and no button was added for it.
        XCTAssertFalse(app.buttons["editTitleButton"].exists)

        tapEndOfTitle(title)
        waitForKeyboard(app)
        title.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 5))
        title.typeText("Garlic Toast\n")  // Return finishes editing
        XCTAssertEqual(title.value as? String, "Garlic Toast")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5), "Return closes the keyboard")
        snap(app, "10-title-edited")

        app.buttons["backButton"].tap()
        let row = app.buttons["recipeRow"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(row.label.contains("Garlic Toast"))
    }

    @MainActor
    func testAnEmptyTitleShowsTheTitleHintAndCanBeNamedAndClearedAgain() throws {
        let app = launchWithRecipe(ingredients: "2 cups flour\n1 cup water", steps: "1. Mix.\n2. Bake.")
        let title = titleField(app)
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertEqual(title.value as? String, "Add Title", "the faded hint")
        snap(app, "11-title-hint")

        title.tap()
        waitForKeyboard(app)
        title.typeText("Plain Bread\n")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5))
        XCTAssertEqual(title.value as? String, "Plain Bread")

        // Clearing it again brings the hint back, and the list says "Untitled recipe".
        tapEndOfTitle(title)
        waitForKeyboard(app)
        title.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 11))
        title.typeText("\n")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5))
        XCTAssertEqual(title.value as? String, "Add Title")
        app.buttons["backButton"].tap()
        let row = app.buttons["recipeRow"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(row.label.contains("Untitled recipe"))
    }

    // MARK: Search

    @MainActor
    func testSearchListsNamesUntilTypedThenFiltersTheCards() throws {
        let app = launchApp()
        for name in ["Soup", "Bread"] {
            openNewRecipe(app)
            typeTitle(app, name)
            app.buttons["backButton"].tap()
            XCTAssertTrue(app.buttons["searchButton"].waitForExistence(timeout: 5))
        }
        XCTAssertEqual(app.buttons.matching(identifier: "recipeRow").count, 2)
        XCTAssertFalse(app.textFields["searchField"].exists, "the field is hidden until the icon is tapped")

        // Open and empty: just the names, with no plus card.
        app.buttons["searchButton"].tap()
        let field = app.textFields["searchField"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        waitForKeyboard(app)
        XCTAssertEqual(app.buttons.matching(identifier: "recipeRow").count, 2, "no input filters nothing")
        XCTAssertFalse(app.buttons["addRecipeButton"].exists, "a list of names has no plus card")

        // Typing filters the thumbnail cards.
        field.typeText("sou")
        XCTAssertEqual(app.buttons.matching(identifier: "recipeRow").count, 1)
        XCTAssertTrue(app.buttons["recipeRow"].firstMatch.label.contains("Soup"))
        XCTAssertFalse(app.buttons["addRecipeButton"].exists, "search results have no plus card")
        snap(app, "5-search")

        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 3))
        XCTAssertEqual(app.buttons.matching(identifier: "recipeRow").count, 2)
        XCTAssertFalse(app.buttons["addRecipeButton"].exists, "back to the list of names")

        field.typeText("zzz")
        XCTAssertEqual(app.buttons.matching(identifier: "recipeRow").count, 0)

        // Closing the field clears the search.
        app.buttons["searchButton"].tap()
        XCTAssertFalse(field.exists)
        XCTAssertEqual(app.buttons.matching(identifier: "recipeRow").count, 2)
        XCTAssertTrue(app.buttons["addRecipeButton"].exists)
    }

    @MainActor
    func testATapOnAnEmptyPartOfThePageClosesTheSearch() throws {
        let app = launchApp()
        openNewRecipe(app)
        typeTitle(app, "Soup")
        app.buttons["backButton"].tap()
        let search = app.buttons["searchButton"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        let field = app.textFields["searchField"]
        // Below the one name or row of cards, and above the keyboard.
        let empty = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.52))
        func openSearch() {
            search.tap()
            XCTAssertTrue(field.waitForExistence(timeout: 5))
            waitForKeyboard(app)
        }
        func assertClosed(_ message: String) {
            XCTAssertTrue(field.waitForNonExistence(timeout: 5), message)
            XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5), message)
            XCTAssertTrue(app.buttons["addRecipeButton"].exists, "the cards are back")
        }

        // The field itself keeps the search open.
        openSearch()
        field.tap()
        sleep(1)
        XCTAssertTrue(field.exists)

        // Below the list of names.
        empty.tap()
        assertClosed("closed by a tap below the names")

        // On the heading.
        openSearch()
        app.staticTexts["My Recipes"].tap()
        assertClosed("closed by a tap on the heading")

        // Below the filtered cards; what was typed is cleared.
        openSearch()
        field.typeText("sou")
        XCTAssertTrue(app.buttons["Clear search"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["addRecipeButton"].exists, "search results have no plus card")
        empty.tap()
        assertClosed("closed by a tap below the cards")
        openSearch()
        XCTAssertFalse(app.buttons["Clear search"].exists, "the search starts empty again")

        // A name still opens its recipe.
        app.buttons["recipeRow"].firstMatch.tap()
        XCTAssertTrue(titleField(app).waitForExistence(timeout: 5))
    }

    // MARK: The source link

    @MainActor
    func testSourceLinkCanBeAddedEditedAndRemoved() throws {
        let app = launchWithRecipe(
            ingredients: "2 slices bread\n1 tbsp butter",
            steps: "1. Toast the bread.\n2. Spread the butter."
        )
        snap(app, "12-no-source-link")

        // No link yet, so no Source link section and no pencil; it is added from the plus.
        XCTAssertFalse(app.staticTexts["Source link"].exists)
        XCTAssertFalse(app.buttons["editSourceLinkButton"].exists)
        app.buttons["addSectionButton"].tap()
        app.buttons["Source link"].tap()

        // A pop-up with a field to paste or type into, and a check at its end instead of buttons.
        let title = app.staticTexts["Add source link"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        let field = app.textFields["sourceLinkField"]
        let check = app.buttons["saveSourceLinkButton"]
        XCTAssertTrue(check.exists)
        XCTAssertFalse(app.buttons["Cancel"].exists)
        XCTAssertFalse(app.buttons["removeSourceLinkButton"].exists, "no link to remove yet")
        XCTAssertGreaterThan(check.frame.minX, field.frame.maxX - 1, "the check is at the end of the field")
        waitForKeyboard(app)

        // A tap outside closes it and saves nothing.
        field.typeText("youtube.com/watch?v=abc")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
        XCTAssertTrue(title.waitForNonExistence(timeout: 5))
        XCTAssertFalse(app.descendants(matching: .any)["sourceLink"].exists)
        app.buttons["addSectionButton"].tap()
        app.buttons["Source link"].tap()
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        waitForKeyboard(app)

        // Something that is not a link is not saved.
        field.typeText("hello")
        check.tap()
        XCTAssertTrue(app.staticTexts["That doesn't look like a web link."].waitForExistence(timeout: 5))
        XCTAssertTrue(title.exists)
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 5))
        field.typeText("youtube.com/watch?v=abc")
        sleep(1)
        snap(app, "13-add-source-link")
        check.tap()
        XCTAssertTrue(title.waitForNonExistence(timeout: 5))

        // Saved: the section shows the link and a pencil.
        let link = app.descendants(matching: .any)["sourceLink"]
        XCTAssertTrue(link.waitForExistence(timeout: 5))
        XCTAssertTrue(link.label.contains("youtube.com/watch?v=abc"))
        XCTAssertTrue(app.staticTexts["Source link"].exists)
        snap(app, "14-source-link-saved")

        // Edit shows the saved link, and Remove takes it away again.
        app.buttons["editSourceLinkButton"].tap()
        XCTAssertTrue(app.staticTexts["Edit source link"].waitForExistence(timeout: 5))
        XCTAssertTrue((field.value as? String ?? "").contains("youtube.com/watch?v=abc"))
        let pencil = app.buttons["changeSourceLinkButton"]
        XCTAssertTrue(pencil.exists, "a saved link has the edit icon")
        XCTAssertFalse(check.exists)
        sleep(1)
        snap(app, "13-edit-source-link")
        pencil.tap()
        XCTAssertTrue(check.waitForExistence(timeout: 5), "editing: the check saves it")
        app.buttons["removeSourceLinkButton"].tap()
        XCTAssertTrue(app.staticTexts["Source link"].waitForNonExistence(timeout: 5))
        XCTAssertFalse(app.descendants(matching: .any)["sourceLink"].exists)
    }

    // MARK: The list

    @MainActor
    func testHoldingACardOffersDelete() throws {
        let app = launchWithRecipe(
            title: "Toast",
            ingredients: "2 slices bread\n1 tbsp butter",
            steps: "1. Toast the bread.\n2. Spread the butter."
        )
        XCTAssertTrue(app.staticTexts["2 slices bread"].waitForExistence(timeout: 5))

        app.buttons["backButton"].tap()
        let row = app.buttons["recipeRow"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))

        row.press(forDuration: 1)
        app.buttons["Delete"].tap()
        XCTAssertTrue(app.buttons["recipeRow"].waitForNonExistence(timeout: 5), "the card is gone")
        XCTAssertTrue(app.buttons["addRecipeButton"].exists)

        // It is not gone for good: it waits in Recently deleted, under the search.
        app.buttons["searchButton"].tap()
        let header = app.buttons["recentlyDeletedHeader"]
        XCTAssertTrue(header.waitForExistence(timeout: 5))
        XCTAssertEqual(header.label, "Recently deleted (1)")
    }

    @MainActor
    func testHoldingACardOffersEditThumbnailInsideTheCard() throws {
        let app = launchApp()
        addCard(app)
        let row = app.buttons["recipeRow"].firstMatch
        row.press(forDuration: 1)

        let edit = app.buttons["editThumbnailButton"]
        XCTAssertTrue(edit.waitForExistence(timeout: 5))
        XCTAssertTrue(row.frame.contains(edit.frame), "the menu is inside the thumbnail")
        XCTAssertTrue(row.frame.contains(app.buttons["deleteRecipeButton"].frame))
        edit.tap()

        XCTAssertTrue(app.staticTexts["Edit thumbnail"].waitForExistence(timeout: 5), "the picture choices are for the thumbnail")
        app.buttons["Choose from library"].tap()
        XCTAssertTrue(app.buttons["usePhotoButton"].waitForExistence(timeout: 5), "cropped first")
        app.buttons["usePhotoButton"].tap()
        XCTAssertTrue(app.buttons["recipeRow"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons.matching(identifier: "recipeRow").count, 1, "it changed the card, not added one")
        XCTAssertFalse(app.buttons["editThumbnailButton"].exists, "the menu closed")
    }

    @MainActor
    func testAFullHomeScreenScrollsToThePlusCard() throws {
        let app = launchApp()
        for _ in 0..<7 { addCard(app) }
        XCTAssertTrue(app.staticTexts["My Recipes"].isHittable)

        let plus = app.buttons["addRecipeButton"]
        var swipes = 0
        while !plus.isHittable, swipes < 6 {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(plus.isHittable, "the plus card is at the end of the cards")
        XCTAssertTrue(app.staticTexts["My Recipes"].isHittable, "the title stays in place")
    }

    @MainActor
    func testTheSectionPhotoChoicesAreTakePhotoThenLibraryAndNothingElse() throws {
        let app = launchApp()
        openNewRecipe(app)
        XCTAssertTrue(app.buttons["Notes"].waitForExistence(timeout: 8), "the sections sheet")
        app.buttons["Notes"].tap()
        XCTAssertTrue(app.staticTexts["Add notes"].waitForExistence(timeout: 5), "the title says what is being added")
        XCTAssertTrue(app.buttons["Choose from library"].exists)
        XCTAssertFalse(app.buttons["Paste text"].exists)
        XCTAssertTrue(cardEditor(app, "notes").exists, "the empty section is open behind the choices")
    }

    @MainActor
    func testScanTextInTheMoreMenuReadsAPhotoIntoTheCardBeingEdited() throws {
        let app = launchApp(photoText: ["notes": "Rest the dough."])
        openNewRecipe(app)
        fill(app, "Notes")
        app.staticTexts["noteText"].tap()
        let editor = cardEditor(app, "notes")
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        waitForKeyboard(app)
        // The Simulator has no camera, so scanning reads a library picture.
        app.buttons["moreButton"].tap()
        XCTAssertTrue(app.buttons["Scan text"].waitForExistence(timeout: 5))
        app.buttons["Scan text"].tap()
        // The Simulator's library picture is cropped first, like a camera photo.
        XCTAssertTrue(app.buttons["usePhotoButton"].waitForExistence(timeout: 5), "the crop screen")
        app.buttons["usePhotoButton"].tap()
        let added = NSPredicate { _, _ in (self.cardEditor(app, "notes").value as? String)?.contains("Rest the dough.\nRest the dough.") == true }
        let expectation = XCTNSPredicateExpectation(predicate: added, object: nil)
        XCTAssertEqual(XCTWaiter().wait(for: [expectation], timeout: 10), .completed, "the photo's text was added after the note")
    }

    @MainActor
    func testAddFromLibraryInTheMoreMenuAddsThePhotosTextToTheCard() throws {
        let app = launchApp(photoText: ["notes": "Rest the dough."])
        openNewRecipe(app)
        fill(app, "Notes")
        app.staticTexts["noteText"].tap()
        XCTAssertTrue(cardEditor(app, "notes").waitForExistence(timeout: 5))
        waitForKeyboard(app)

        app.buttons["moreButton"].tap()
        let library = app.buttons["Add from library"]
        XCTAssertTrue(library.waitForExistence(timeout: 5))
        // Between Scan text and Delete section.
        XCTAssertGreaterThan(library.frame.minY, app.buttons["Scan text"].frame.minY)
        XCTAssertLessThan(library.frame.minY, app.buttons["Delete section"].frame.minY)
        sleep(1)
        snap(app, "19-dots-menu-library")
        library.tap()
        XCTAssertTrue(app.buttons["usePhotoButton"].waitForExistence(timeout: 5), "cropped first")
        app.buttons["usePhotoButton"].tap()
        let added = NSPredicate { _, _ in (self.cardEditor(app, "notes").value as? String)?.contains("Rest the dough.\nRest the dough.") == true }
        XCTAssertEqual(XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: added, object: nil)], timeout: 15), .completed, "the photo's text was added after the note")
    }

    @MainActor
    func testTheLinkButtonAboveTheKeyboardOpensTheSourceLinkPopUp() throws {
        let app = launchApp(photoText: ["notes": "Rest the dough."])
        openNewRecipe(app)
        fill(app, "Notes")
        app.staticTexts["noteText"].tap()
        XCTAssertTrue(cardEditor(app, "notes").waitForExistence(timeout: 5))
        waitForKeyboard(app)

        app.buttons["linkButton"].tap()
        XCTAssertTrue(app.staticTexts["Add source link"].waitForExistence(timeout: 5), "the add source link pop-up")
        XCTAssertTrue(app.textFields["sourceLinkField"].exists)
    }

    /// Two recipes, Soup and Bread, and the search list open with their names.
    private func openNameListWithSoupAndBread(_ app: XCUIApplication) -> XCUIElement {
        for name in ["Soup", "Bread"] {
            openNewRecipe(app)
            typeTitle(app, name)
            app.buttons["backButton"].tap()
            XCTAssertTrue(app.buttons["searchButton"].waitForExistence(timeout: 5))
        }
        app.buttons["searchButton"].tap()
        XCTAssertTrue(app.textFields["searchField"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons.matching(identifier: "recipeRow").count, 2)
        let soup = app.buttons.matching(identifier: "recipeRow").matching(NSPredicate(format: "label CONTAINS 'Soup'")).firstMatch
        XCTAssertTrue(soup.waitForExistence(timeout: 5))
        return soup
    }

    /// A swipe to the left that is long enough to leave the bin showing.
    private func swipeOpen(_ row: XCUIElement) {
        row.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: row.coordinate(withNormalizedOffset: CGVector(dx: 0.55, dy: 0.5)))
    }

    /// Touches the bin where it is. On iOS 26 the test runner calls it "not hittable" although a touch there reaches it.
    @MainActor
    private func tapBin(_ bin: XCUIElement) {
        bin.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    }

    @MainActor
    func testSwipingANameShowsOnlyTheBin() throws {
        let app = launchApp()
        let soup = openNameListWithSoupAndBread(app)
        swipeOpen(soup)

        XCTAssertTrue(app.buttons["deleteButton"].waitForExistence(timeout: 5), "the bin shows")
        XCTAssertFalse(app.buttons["keepButton"].exists, "and no other button")
        XCTAssertEqual(app.buttons.matching(identifier: "recipeRow").count, 2, "and nothing is deleted yet")
        sleep(1)
        snap(app, "18-bin-only")
    }

    @MainActor
    func testTappingTheBinDeletesTheRecipe() throws {
        let app = launchApp()
        let soup = openNameListWithSoupAndBread(app)
        swipeOpen(soup)
        let delete = app.buttons["deleteButton"]
        XCTAssertTrue(delete.waitForExistence(timeout: 5))
        tapBin(delete)

        XCTAssertTrue(soup.waitForNonExistence(timeout: 5), "Soup is gone")
        XCTAssertEqual(app.buttons.matching(identifier: "recipeRow").count, 1)
        XCTAssertTrue(app.buttons.matching(identifier: "recipeRow").firstMatch.label.contains("Bread"))
    }

    @MainActor
    func testSlidingTheNameBackToTheRightCancelsTheDelete() throws {
        let app = launchApp()
        let soup = openNameListWithSoupAndBread(app)
        swipeOpen(soup)
        let delete = app.buttons["deleteButton"]
        XCTAssertTrue(delete.waitForExistence(timeout: 5))

        soup.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: soup.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5)))
        XCTAssertTrue(delete.waitForNonExistence(timeout: 5), "the bin goes with it")
        XCTAssertEqual(app.buttons.matching(identifier: "recipeRow").count, 2, "both names are there")
        XCTAssertTrue(app.textFields["searchField"].exists, "and the recipe did not open")
    }

    @MainActor
    func testSwipingFarLeftDoesNotDeleteAndTheBinStaysWhereItWas() throws {
        let app = launchApp()
        let soup = openNameListWithSoupAndBread(app)
        // All the way across.
        soup.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: soup.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5)))
        let delete = app.buttons["deleteButton"]
        XCTAssertTrue(delete.waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons.matching(identifier: "recipeRow").count, 2, "a long swipe deletes nothing")
        let place = delete.frame
        sleep(1)
        XCTAssertEqual(delete.frame.minX, place.minX, accuracy: 1, "it has come to rest")
        // The slide is no longer than it was (a little over 100 points), and the bin is in the middle of it.
        XCTAssertEqual(delete.frame.width, 108, accuracy: 6, "the slide is no longer than before")
        // The list's right edge is 16 points in from the screen's, and the bin is in the middle of the strip.
        XCTAssertEqual(delete.frame.midX, app.frame.width - 16 - delete.frame.width / 2, accuracy: 6, "the bin is in the middle of the room the row left")

        // A tap on the row, and waiting, change nothing.
        soup.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5)).tap()
        XCTAssertTrue(app.textFields["searchField"].exists, "the recipe did not open")
        sleep(2)
        XCTAssertTrue(delete.exists)
        XCTAssertEqual(app.buttons.matching(identifier: "recipeRow").count, 2)
    }

    @MainActor
    func testASwipeThatStopsShortSpringsBack() throws {
        let app = launchApp()
        let soup = openNameListWithSoupAndBread(app)
        soup.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: soup.coordinate(withNormalizedOffset: CGVector(dx: 0.52, dy: 0.5)))
        sleep(1)
        XCTAssertFalse(app.buttons["deleteButton"].exists)
        XCTAssertEqual(app.buttons.matching(identifier: "recipeRow").count, 2)
        XCTAssertTrue(app.textFields["searchField"].exists, "and the recipe did not open")
    }

    @MainActor
    func testTheNameListScrollsUpAndDownWhenThereAreMoreNamesThanFit() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-inMemoryStore", "-fakePhoto", "-seedRecipes", "16"]
        app.launch()
        XCTAssertTrue(app.buttons["searchButton"].waitForExistence(timeout: 10))
        app.buttons["searchButton"].tap()
        XCTAssertTrue(app.textFields["searchField"].waitForExistence(timeout: 5))
        let first = app.buttons.matching(identifier: "recipeRow").matching(NSPredicate(format: "label BEGINSWITH 'Recipe 1,'")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        let last = app.buttons.matching(identifier: "recipeRow").matching(NSPredicate(format: "label BEGINSWITH 'Recipe 16,'")).firstMatch
        XCTAssertFalse(last.exists && last.isHittable, "the last name is below what fits")
        let top = first.frame.minY

        // Up with the finger: the list moves, and the last name comes into view.
        for _ in 0..<4 {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)))
        }
        XCTAssertTrue(last.waitForExistence(timeout: 5))
        sleep(1)
        snap(app, "19-scrolled-name-list")
        // The names that scrolled off are not kept, so the first one is gone from the screen.
        XCTAssertFalse(first.exists && first.isHittable, "the list moved up")
        XCTAssertLessThan(last.frame.maxY, app.keyboards.firstMatch.frame.minY, "the last name is above the keyboard, so it can be reached")
        sleep(1)
        snap(app, "19-scrolled-name-list")

        // And back down.
        // (Starting in the list, below the search field, so the drags are the list's.)
        for _ in 0..<6 {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.28)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.58)))
        }
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        XCTAssertEqual(first.frame.minY, top, accuracy: 3, "back at the top")
    }

    @MainActor
    func testADeletedNameGoesToRecentlyDeletedAndCanBeRestored() {
        let app = launchApp()
        let soup = openNameListWithSoupAndBread(app)
        let header = app.buttons["recentlyDeletedHeader"]
        XCTAssertFalse(header.exists, "nothing is deleted yet")

        swipeOpen(soup)
        tapBin(app.buttons["deleteButton"].firstMatch)

        XCTAssertTrue(header.waitForExistence(timeout: 5))
        XCTAssertEqual(header.label, "Recently deleted (1)")
        let deleted = app.descendants(matching: .any)["deletedRow"]
        XCTAssertFalse(deleted.exists, "it starts folded")
        snap(app, "recently-deleted-folded")

        header.tap()
        XCTAssertTrue(deleted.waitForExistence(timeout: 5))
        XCTAssertTrue(deleted.label.hasSuffix(", deleted today"), deleted.label)
        snap(app, "recently-deleted-open")

        // Tapping it does not open it.
        deleted.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.5)).tap()
        XCTAssertTrue(header.exists)

        app.buttons["restoreButton"].tap()
        XCTAssertTrue(soup.waitForExistence(timeout: 5), "it is back among the names")
        XCTAssertFalse(header.exists)
        XCTAssertFalse(deleted.exists)
    }

    @MainActor
    func testADeletedNameCanBeDeletedForever() {
        let app = launchApp()
        let soup = openNameListWithSoupAndBread(app)
        swipeOpen(soup)
        tapBin(app.buttons["deleteButton"].firstMatch)
        let header = app.buttons["recentlyDeletedHeader"]
        XCTAssertTrue(header.waitForExistence(timeout: 5))
        header.tap()
        let deleted = app.descendants(matching: .any)["deletedRow"]
        XCTAssertTrue(deleted.waitForExistence(timeout: 5))

        swipeOpen(deleted)
        let forever = app.buttons["Delete forever"]
        XCTAssertTrue(forever.waitForExistence(timeout: 5))
        snap(app, "recently-deleted-swiped")
        tapBin(forever)

        XCTAssertTrue(deleted.waitForNonExistence(timeout: 5))
        XCTAssertFalse(header.exists)
        XCTAssertFalse(soup.exists)
    }

    @MainActor
    func testTappingANameInTheSearchListStillOpensIt() throws {
        let app = launchApp()
        let soup = openNameListWithSoupAndBread(app)
        soup.tap()
        XCTAssertTrue(titleField(app).waitForExistence(timeout: 5))
    }

    @MainActor
    func testTappingElsewhereClosesTheCardMenuWithoutDoingAnything() throws {
        let app = launchApp()
        addCard(app)
        let row = app.buttons["recipeRow"].firstMatch

        // On the page below the card.
        row.press(forDuration: 1)
        XCTAssertTrue(app.buttons["editThumbnailButton"].waitForExistence(timeout: 5))
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.85)).tap()
        XCTAssertTrue(app.buttons["editThumbnailButton"].waitForNonExistence(timeout: 5), "closed by a tap below")
        XCTAssertEqual(app.buttons.matching(identifier: "recipeRow").count, 1, "nothing was deleted")
        XCTAssertFalse(app.staticTexts["Add a thumbnail"].exists)

        // On the title.
        row.press(forDuration: 1)
        XCTAssertTrue(app.buttons["editThumbnailButton"].waitForExistence(timeout: 5))
        app.staticTexts["My Recipes"].tap()
        XCTAssertTrue(app.buttons["editThumbnailButton"].waitForNonExistence(timeout: 5), "closed by a tap on the title")

        // On the card itself: it only closes the menu, and the recipe does not open.
        row.press(forDuration: 1)
        XCTAssertTrue(app.buttons["editThumbnailButton"].waitForExistence(timeout: 5))
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3)).tap()
        XCTAssertTrue(app.buttons["editThumbnailButton"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["My Recipes"].exists, "still on the home screen")
    }

    @MainActor
    func testDeleteSectionInTheMoreMenuRemovesTheWholeSection() throws {
        let app = launchApp(photoText: ["notes": "Rest the dough.", "ingredients": "2 eggs"])
        openNewRecipe(app)
        fill(app, "Notes")
        fill(app, "Ingredients")
        app.staticTexts["noteText"].tap()
        XCTAssertTrue(cardEditor(app, "notes").waitForExistence(timeout: 5))
        waitForKeyboard(app)

        app.buttons["moreButton"].tap()
        XCTAssertTrue(app.buttons["Delete section"].waitForExistence(timeout: 5))
        app.buttons["Delete section"].tap()

        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Notes"].exists, "the Notes section is gone")
        XCTAssertFalse(app.staticTexts["noteText"].exists)
        XCTAssertTrue(app.staticTexts["2 eggs"].exists, "the other section stays")
        XCTAssertTrue(app.buttons["addSectionButton"].exists)
    }

    @MainActor
    func testTheDotsMenuClosesWithATapElsewhereAndHasEvenSides() throws {
        let app = launchApp(photoText: ["notes": "Rest the dough."])
        openNewRecipe(app)
        fill(app, "Notes")
        app.staticTexts["noteText"].tap()
        XCTAssertTrue(cardEditor(app, "notes").waitForExistence(timeout: 5))
        waitForKeyboard(app)

        app.buttons["moreButton"].tap()
        let delete = app.buttons["Delete section"]
        XCTAssertTrue(delete.waitForExistence(timeout: 5))
        sleep(1)
        snap(app, "14-dots-menu")
        // The menu's top is level with the check button's, and it ends before it. Its first row is 6 points down.
        let check = app.buttons["checkButton"].frame
        XCTAssertEqual(app.buttons["Scan text"].frame.minY - 6, check.minY, accuracy: 1)
        XCTAssertLessThan(delete.frame.maxX, check.minX)
        // (The dots are hidden under their menu: seen in the screenshot above, which a test cannot read.)

        app.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.45)).tap()
        XCTAssertTrue(delete.waitForNonExistence(timeout: 5), "a tap elsewhere closes the menu")
        XCTAssertTrue(cardEditor(app, "notes").exists, "and the card is still being edited")
    }
}
