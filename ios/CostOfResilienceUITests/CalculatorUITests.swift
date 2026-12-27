import XCTest

final class CalculatorUITests: XCTestCase {
    private var app: XCUIApplication!

    @MainActor
    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchEnvironment["SCENARIO_SUITE"] = "ui-\(UUID())"
        app.launchArguments = ["-AppleLocale", "en_US", "-AppleLanguages", "(en)"]
    }

    @MainActor
    private func launch(skippingTour: Bool = true) {
        if skippingTour { app.launchArguments += ["-tour.completed", "YES"] }
        app.launch()
    }

    @MainActor
    func testDialOptimizeUndoAndRelaunch() {
        launch()
        let monthly = app.descendants(matching: .any)["monthly-cost"]
        XCTAssertTrue(monthly.waitForExistence(timeout: 10))
        XCTAssertEqual(monthly.value as? String, "$548")
        capture("1-default")

        app.steppers.firstMatch.buttons.element(boundBy: 1).tap()
        expect(monthly, "$591")

        app.buttons["Optimize mix"].tap()
        XCTAssertTrue(app.staticTexts["optimizer-note"].waitForExistence(timeout: 5))
        expect(monthly, "$1,022")
        capture("2-optimized")

        app.buttons["Undo"].tap()
        expect(monthly, "$591")

        app.terminate()
        app.launch()
        expect(monthly, "$591")
    }

    @MainActor
    func testTypingKeepsFocusAndUpdatesResults() {
        launch()
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'API Gateway'")).firstMatch
            .coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5)).tap() // clear of the floating button
        let cost = app.textFields["Hourly cost per instance, dollars"]
        XCTAssertTrue(cost.waitForExistence(timeout: 5))
        cost.tap()
        // Focusing selects the old value, so typing replaces it.
        sleep(1)
        cost.typeText("1.25")
        XCTAssertEqual(cost.value as? String, "1.25")
        capture("3-editor")
        app.buttons["Done"].tap()
        XCTAssertTrue(app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS '$1,825' OR value CONTAINS '$1,825'"))
            .firstMatch.waitForExistence(timeout: 5))

        // Tapping the label, not just the value, starts editing. Out-of-range input is clamped.
        let availability = app.textFields["Availability per instance, percent"]
        availability.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.5)).tap()
        sleep(1)
        availability.typeText("9")
        app.buttons["Done"].tap()
        XCTAssertEqual(availability.value as? String, "50")
    }

    @MainActor
    func testPresetFromMenu() {
        launch()
        app.buttons["Add"].tap()
        app.buttons["Replace with preset"].tap()
        app.buttons["Large distributed"].tap()
        expect(app.descendants(matching: .any)["monthly-cost"], "$2,767")
        capture("4-large")
    }

    @MainActor
    func testTourRunsOnceAndCanBeReplayed() {
        launch(skippingTour: false)
        let title = app.staticTexts["tour-title"]
        XCTAssertTrue(title.waitForExistence(timeout: 10))
        for (index, expected) in ["What does another nine cost?", "Set your goal", "Build your service path"].enumerated() {
            XCTAssertTrue(app.staticTexts[expected].waitForExistence(timeout: 5))
            sleep(1)
            capture("tour-\(index + 1)")
            app.buttons["Next"].tap()
        }
        XCTAssertTrue(app.staticTexts["Find the cheapest mix"].waitForExistence(timeout: 5))
        sleep(1)
        capture("tour-4")
        app.buttons["Get started"].tap()
        XCTAssertTrue(title.waitForNonExistence(timeout: 5))

        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["Optimize mix"].waitForExistence(timeout: 10))
        XCTAssertFalse(title.waitForExistence(timeout: 3))

        let replay = app.buttons["Show tour"]
        for _ in 0..<4 where !(replay.exists && replay.isHittable) { app.swipeUp() }
        replay.tap()
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        app.buttons["Skip tour"].tap()
        XCTAssertTrue(title.waitForNonExistence(timeout: 5))
    }

    @MainActor
    func testChartFollowsTheMix() {
        launch()
        let takeaway = app.staticTexts["chart-takeaway"]
        for _ in 0..<4 where !(takeaway.exists && takeaway.isHittable) { app.swipeUp() }
        XCTAssertTrue(takeaway.label.hasPrefix("More redundancy still pays"), takeaway.label)
        // A slow drag stops without coasting, so the whole chart is in view.
        let list = app.collectionViews.firstMatch
        list.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.75))
            .press(forDuration: 0.05, thenDragTo: list.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.68)),
                   withVelocity: .slow, thenHoldForDuration: 0.3)
        capture("chart-1")
        app.buttons["Optimize mix"].tap()
        let updated = expectation(for: NSPredicate(format: "label BEGINSWITH 'Your mix has the lowest'"), evaluatedWith: takeaway)
        wait(for: [updated], timeout: 5)
        sleep(1)
        capture("chart-2")

        // Dragging across the chart reads out other mixes.
        let chart = app.descendants(matching: .any)["cost-chart"].firstMatch
        chart.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.5))
            .press(forDuration: 0.6, thenDragTo: chart.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.5)),
                   withVelocity: .slow, thenHoldForDuration: 1)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Your mix: '")).firstMatch.waitForExistence(timeout: 5))
    }

    @MainActor
    private func expect(_ element: XCUIElement, _ value: String) {
        let matched = expectation(for: NSPredicate(format: "value == %@", value), evaluatedWith: element)
        wait(for: [matched], timeout: 5)
    }

    @MainActor
    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
