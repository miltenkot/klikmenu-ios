#if DEBUG
import KlikMenuCore

struct UITestMenuAPI: KlikMenuAPIClient {
    let scenario: UITestConfiguration.MenuScenario

    func fetchMenu(slug: String, locale: SupportedLocale) async throws -> RestaurantMenu {
        if scenario == .notFound { throw APIError.notFound }
        let soup = MenuItem(
            id: "soup", categoryID: "food", subcategoryID: nil, name: "Zupa testowa",
            description: "Pyszna zupa", ingredients: "Marchew", servingSize: nil, allergens: [],
            price: "12.50", dietaryType: .none, position: 0, isAvailable: true,
            imageKey: scenario == .images ? "ui-test-soup" : nil,
            imageURL: scenario == .images ? UITestImageFixtures.Fixture.soup.url : nil
        )
        let pizza = MenuItem(
            id: "pizza", categoryID: "food", subcategoryID: nil, name: "Pizza testowa",
            description: nil, ingredients: nil, servingSize: nil, allergens: [], price: "20.00",
            variants: [
                MenuItemVariant(id: "small", label: "Mała", detail: nil, price: "20.00", position: 0),
                MenuItemVariant(id: "large", label: "Duża", detail: nil, price: "30.00", position: 1)
            ],
            dietaryType: .vegetarian, position: 1, isAvailable: true,
            imageKey: scenario == .images ? "ui-test-pizza" : nil,
            imageURL: scenario == .images ? UITestImageFixtures.Fixture.pizza.url : nil
        )
        let categories = scenario == .empty ? [] : [
            MenuCategory(id: "food", name: "Dania testowe", description: nil, position: 0,
                         items: [soup, pizza], subcategories: [])
        ]
        return RestaurantMenu(
            id: "ui-test", name: "Restauracja testowa", slug: slug,
            description: nil, address: nil, phone: nil, currency: "PLN",
            heroImageKey: scenario == .images ? "ui-test-hero" : nil,
            heroImageURL: scenario == .images ? UITestImageFixtures.Fixture.hero.url : nil,
            orderListEnabled: true, categories: categories
        )
    }

    func fetchFeedbackConfig(slug: String) async throws -> FeedbackConfig {
        FeedbackConfig(enabled: true, restaurantName: "Restauracja testowa",
                       waiters: [PublicWaiter(id: "waiter", name: "Anna", photoURL: nil)])
    }

    func submitFeedback(slug: String, request: FeedbackRequest) async throws -> SubmitFeedbackResponseDTO {
        SubmitFeedbackResponseDTO(accepted: true)
    }
}
#endif
