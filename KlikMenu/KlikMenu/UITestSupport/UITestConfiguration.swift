#if DEBUG
import Foundation

struct UITestConfiguration: Sendable, Equatable {
    enum MenuScenario: Sendable {
        case standard
        case images
        case empty
        case notFound
    }

    static let menuSlug = "ui-test-menu"
    static let current = UITestConfiguration(arguments: ProcessInfo.processInfo.arguments)

    let scenario: MenuScenario
    let keepOrder: Bool

    init?(arguments: [String]) {
        guard arguments.contains("-ui-test-menu") else { return nil }
        keepOrder = arguments.contains("-ui-test-keep-order")
        if arguments.contains("-ui-test-not-found") {
            scenario = .notFound
        } else if arguments.contains("-ui-test-empty") {
            scenario = .empty
        } else if arguments.contains("-ui-test-images") {
            scenario = .images
        } else {
            scenario = .standard
        }
    }
}
#endif
