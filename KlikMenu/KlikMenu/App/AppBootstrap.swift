import Foundation
import KlikMenuCore

@MainActor
enum AppBootstrap {
    static func configure() {
        ImageURLCacheConfiguration.configureIfNeeded()
        #if DEBUG
        prepareUITestEnvironment(configuration: UITestConfiguration.current)
        #endif
    }

    #if DEBUG
    static func prepareUITestEnvironment(
        configuration: UITestConfiguration?,
        defaults: UserDefaults = .standard
    ) {
        guard let configuration, !configuration.keepOrder else { return }
        OrderListUITestSupport.clear(restaurantSlug: UITestConfiguration.menuSlug, defaults: defaults)
    }
    #endif
}
