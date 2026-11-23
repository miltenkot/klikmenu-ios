#if DEBUG
import KlikMenuCore
import SwiftUI

struct UITestMenuHost: View {
    let configuration: UITestConfiguration
    @State private var viewModel: RestaurantMenuViewModel?

    private static let imageCache = URLCache(memoryCapacity: 100 * 1024 * 1024, diskCapacity: 0)
    private static let imageLoader = CachedImageLoader(session: imageSession, urlCache: imageCache)

    private static let imageSession: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = imageCache
        configuration.protocolClasses = [UITestImageURLProtocol.self]
        configuration.requestCachePolicy = .useProtocolCachePolicy
        return URLSession(configuration: configuration)
    }()

    var body: some View {
        if #available(iOS 27.0, *), configuration.scenario == .images {
            menuContent
                .environment(\.cachedImageLoader, Self.imageLoader)
                .asyncImageURLSession(Self.imageSession)
        } else if configuration.scenario == .images {
            menuContent.environment(\.cachedImageLoader, Self.imageLoader)
        } else {
            menuContent
        }
    }

    private var menuContent: some View {
        Group {
            if let viewModel {
                RestaurantMenuView(
                    slug: UITestConfiguration.menuSlug,
                    viewModel: viewModel
                )
            } else {
                MenuLoadingView()
            }
        }
        .overlay(alignment: .bottom) {
            if configuration.scenario == .images {
                let missing = UITestImageFixtures.Fixture.allCases.filter {
                    UITestImageFixtures.resourceURL(for: $0) == nil
                }
                if !missing.isEmpty {
                    Text("Missing UI test fixtures: \(missing.map(\.rawValue).joined(separator: ", "))")
                        .font(.caption)
                        .accessibilityIdentifier("uiTestMissingImageFixtures")
                }
            }
        }
        .task {
            if viewModel == nil {
                viewModel = RestaurantMenuViewModel(api: UITestMenuAPI(scenario: configuration.scenario))
            }
        }
    }
}
#endif
