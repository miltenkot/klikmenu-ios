import XCTest

@MainActor
struct MenuRobot {
    enum MenuState {
        case loaded
        case images
        case empty
        case notFound

        var arguments: [String] {
            switch self {
            case .loaded: []
            case .images: ["-ui-test-images"]
            case .empty: ["-ui-test-empty"]
            case .notFound: ["-ui-test-not-found"]
            }
        }
    }

    private let app = XCUIApplication()

    func launch(_ state: MenuState = .loaded) {
        XCUIDevice.shared.orientation = .portrait
        app.launchArguments = ["-ui-test-menu", "-AppleLanguages", "(pl)", "-AppleLocale", "pl_PL"] + state.arguments
        app.launch()
    }

    func relaunchKeepingOrder(file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(app.buttons["orderListCircleButton"].waitForExistence(timeout: 5), file: file, line: line)
        app.terminate()
        app.launchArguments.append("-ui-test-keep-order")
        app.launch()
    }

    func stop() {
        app.terminate()
    }

    func openDetails(_ name: String, file: StaticString = #filePath, line: UInt = #line) {
        let button = detailsButton(name)
        XCTAssertTrue(button.waitForExistence(timeout: 10), file: file, line: line)
        button.tap()
    }

    func checkDetails(description: String, item: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(app.buttons["Gotowe"].waitForExistence(timeout: 5), file: file, line: line)
        XCTAssertTrue(app.staticTexts[description].exists, file: file, line: line)
        XCTAssertTrue(app.buttons["Dodaj \(item)"].exists, file: file, line: line)
    }

    func requireImageFixtures() throws {
        XCTAssertTrue(detailsButton("Zupa testowa").waitForExistence(timeout: 10))
        let missing = app.staticTexts["uiTestMissingImageFixtures"]
        if missing.exists {
            throw XCTSkip(missing.label)
        }
    }

    func attachScreenshot() {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "Menu item image"
        attachment.lifetime = .keepAlways
        XCTContext.runActivity(named: "Capture item image") { $0.add(attachment) }
    }

    func closeSheet() {
        app.buttons["Gotowe"].tap()
    }

    func checkMenuItem(_ name: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(detailsButton(name).waitForExistence(timeout: 5), file: file, line: line)
    }

    func addItem(_ name: String, file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons["Dodaj \(name)"]
        XCTAssertTrue(button.waitForExistence(timeout: 10), file: file, line: line)
        if !button.isHittable { app.swipeUp() }
        button.tap()
    }

    func addItemFromDetails(_ name: String, file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons.matching(NSPredicate(format: "label == %@", "Dodaj \(name)")).element(boundBy: 1)
        XCTAssertTrue(button.waitForExistence(timeout: 5), file: file, line: line)
        button.tap()
    }

    func checkCanAddItem(_ name: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(app.buttons["Dodaj \(name)"].waitForExistence(timeout: 5), file: file, line: line)
    }

    func openOrder(file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons["orderListCircleButton"]
        XCTAssertTrue(button.waitForExistence(timeout: 10), file: file, line: line)
        button.tap()
    }

    func checkOrderItem(_ name: String, quantity: Int? = nil, file: StaticString = #filePath, line: UInt = #line) {
        let item = orderItem(name)
        XCTAssertTrue(item.waitForExistence(timeout: 5), file: file, line: line)
        if let quantity {
            let label = app.staticTexts.matching(NSPredicate(
                format: "label CONTAINS %@ AND label CONTAINS %@", name, "Ilość \(quantity)"
            )).firstMatch
            XCTAssertTrue(label.waitForExistence(timeout: 5), file: file, line: line)
        }
    }

    func checkOrderItemAbsent(_ name: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertFalse(orderItem(name).exists, file: file, line: line)
    }

    func changeQuantity(of name: String, increase: Bool) {
        let identifier = increase ? "orderQuantityIncrease" : "orderQuantityDecrease"
        app.cells.buttons.matching(identifier: identifier)
            .matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch.tap()
    }

    func clearOrder(file: StaticString = #filePath, line: UInt = #line) {
        let clear = app.buttons["Wyczyść"]
        XCTAssertTrue(clear.waitForExistence(timeout: 5), file: file, line: line)
        clear.tap()
    }

    func checkClearUnavailable(file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertFalse(app.buttons["Wyczyść"].exists, file: file, line: line)
    }

    func openSearch(file: StaticString = #filePath, line: UInt = #line) {
        let search = app.buttons["menuSearchFloatingButton"].exists
            ? app.buttons["menuSearchFloatingButton"] : app.buttons["menuSystemSearch"]
        XCTAssertTrue(search.waitForExistence(timeout: 10), file: file, line: line)
        search.tap()
    }

    func search(_ query: String, replacing: Bool = false, file: StaticString = #filePath, line: UInt = #line) {
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5), file: file, line: line)
        if replacing {
            field.buttons.firstMatch.tap()
        } else {
            field.tap()
        }
        field.typeText(query)
    }

    func checkSearchResult(_ name: String, visible: Bool, file: StaticString = #filePath, line: UInt = #line) {
        let result = app.cells.buttons.matching(identifier: "menuItemDetailsButton")
            .matching(NSPredicate(format: "label == %@", name)).firstMatch
        if visible {
            XCTAssertTrue(result.waitForExistence(timeout: 5), file: file, line: line)
        } else {
            XCTAssertFalse(result.exists, file: file, line: line)
        }
    }

    func checkNoSearchResults(file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(app.staticTexts["Brak wyników"].waitForExistence(timeout: 5), file: file, line: line)
    }

    func checkEmptyMenu(file: StaticString = #filePath, line: UInt = #line) {
        // Identifier is stable: ContentUnavailableView title is not always a separate staticText.
        XCTAssertTrue(
            app.descendants(matching: .any)["emptyMenuView"].waitForExistence(timeout: 10),
            file: file,
            line: line
        )
    }

    func checkMissingMenu(file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(
            app.descendants(matching: .any)["menuErrorView"].waitForExistence(timeout: 10),
            file: file,
            line: line
        )
        // Action buttons inside ContentUnavailableView keep their localized label, not custom identifiers.
        XCTAssertTrue(
            app.buttons["Spróbuj ponownie"].waitForExistence(timeout: 5),
            file: file,
            line: line
        )
    }

    func openFeedback(file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons["Oceń obsługę"]
        XCTAssertTrue(button.waitForExistence(timeout: 10), file: file, line: line)
        button.tap()
    }

    func checkFeedbackCanBeSubmitted(_ enabled: Bool, file: StaticString = #filePath, line: UInt = #line) {
        let submit = app.buttons["Wyślij opinię"]
        XCTAssertTrue(submit.waitForExistence(timeout: 5), file: file, line: line)
        XCTAssertEqual(submit.isEnabled, enabled, file: file, line: line)
    }

    func selectWaiter(_ name: String) {
        app.buttons["Kelner \(name)"].tap()
    }

    func rate(_ stars: Int) {
        app.buttons["\(stars) z 5 gwiazdek"].tap()
    }

    func submitFeedback() {
        let submit = app.buttons["Wyślij opinię"]
        if !submit.isHittable { app.swipeUp() }
        submit.tap()
    }

    func checkFeedbackSentAndClose(file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(app.staticTexts["Dziękujemy!"].waitForExistence(timeout: 5), file: file, line: line)
        app.buttons["Zamknij"].tap()
        XCTAssertTrue(app.buttons["Oceń obsługę"].waitForExistence(timeout: 5), file: file, line: line)
    }

    private func detailsButton(_ name: String) -> XCUIElement {
        app.buttons.matching(identifier: "menuItemDetailsButton")
            .matching(NSPredicate(format: "label == %@", name)).firstMatch
    }

    private func orderItem(_ name: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
    }
}
