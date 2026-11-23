import XCTest

@MainActor
final class KlikMenuUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testMenuItemWithImageOpensDetails() throws {
        let menu = MenuRobot()
        menu.launch(.images)
        try menu.requireImageFixtures()
        menu.openDetails("Zupa testowa")
        menu.checkDetails(description: "Pyszna zupa", item: "Zupa testowa")
        menu.attachScreenshot()
    }

    func testOpenAndCloseItemDetails() {
        let menu = MenuRobot()
        menu.launch()
        menu.openDetails("Zupa testowa")
        menu.checkDetails(description: "Pyszna zupa", item: "Zupa testowa")
        menu.closeSheet()
        menu.checkMenuItem("Zupa testowa")
    }

    func testAddFromDetailsUpdatesOrder() {
        let menu = MenuRobot()
        menu.launch()
        menu.openDetails("Zupa testowa")
        menu.addItemFromDetails("Zupa testowa")
        menu.closeSheet()
        menu.openOrder()
        menu.checkOrderItem("Zupa testowa")
    }

    func testAddChangeQuantityAndRemoveItem() {
        let menu = MenuRobot()
        menu.launch()
        menu.addItem("Zupa testowa")
        menu.openOrder()
        menu.checkOrderItem("Zupa testowa", quantity: 1)
        menu.changeQuantity(of: "Zupa testowa", increase: true)
        menu.checkOrderItem("Zupa testowa", quantity: 2)
        menu.changeQuantity(of: "Zupa testowa", increase: false)
        menu.checkOrderItem("Zupa testowa", quantity: 1)
        menu.changeQuantity(of: "Zupa testowa", increase: false)
        menu.checkOrderItemAbsent("Zupa testowa")
        menu.checkClearUnavailable()
        menu.closeSheet()
        menu.checkCanAddItem("Zupa testowa")
    }

    func testClearOrderAndDismissSheet() {
        let menu = MenuRobot()
        menu.launch()
        menu.addItem("Zupa testowa")
        menu.openOrder()
        menu.checkOrderItem("Zupa testowa")
        menu.clearOrder()
        menu.checkClearUnavailable()
        menu.checkOrderItemAbsent("Zupa testowa")
        menu.closeSheet()
        menu.checkCanAddItem("Zupa testowa")
    }

    func testAddDifferentVariantsAsSeparateOrderLines() {
        let menu = MenuRobot()
        menu.launch()
        menu.addItem("Pizza testowa, Mała")
        menu.addItem("Pizza testowa, Duża")
        menu.openOrder()
        menu.checkOrderItem("Pizza testowa, Mała")
        menu.checkOrderItem("Pizza testowa, Duża")
        menu.changeQuantity(of: "Pizza testowa, Mała", increase: false)
        menu.checkOrderItemAbsent("Pizza testowa, Mała")
        menu.checkOrderItem("Pizza testowa, Duża")
    }

    func testSearchShowsMatchingItemAndEmptyResults() {
        let menu = MenuRobot()
        menu.launch()
        menu.openSearch()
        menu.search("Zupa")
        menu.checkSearchResult("Zupa testowa", visible: true)
        menu.checkSearchResult("Pizza testowa", visible: false)
        menu.search("nieznane danie", replacing: true)
        menu.checkNoSearchResults()
    }

    func testOrderPersistsAfterRelaunch() {
        let menu = MenuRobot()
        menu.launch()
        menu.addItem("Zupa testowa")
        menu.relaunchKeepingOrder()
        menu.openOrder()
        menu.checkOrderItem("Zupa testowa")
    }

    func testEmptyAndMissingMenu() {
        let menu = MenuRobot()
        menu.launch(.empty)
        menu.checkEmptyMenu()
        menu.stop()
        menu.launch(.notFound)
        menu.checkMissingMenu()
    }

    func testFeedbackRequiresSelectionAndCanBeSubmitted() {
        let menu = MenuRobot()
        menu.launch()
        menu.openFeedback()
        menu.checkFeedbackCanBeSubmitted(false)
        menu.selectWaiter("Anna")
        menu.checkFeedbackCanBeSubmitted(false)
        menu.rate(5)
        menu.checkFeedbackCanBeSubmitted(true)
        menu.submitFeedback()
        menu.checkFeedbackSentAndClose()
    }
}
