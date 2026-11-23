import Foundation
import SwiftUI
import Testing
@testable import KlikMenuCore

@Suite struct CachedAsyncImageTests {
    @Test @MainActor
    func preservesImageConfiguration() throws {
        let url = try #require(URL(string: "https://example.com/menu.png"))
        let view = CachedAsyncImage(url: url, cacheKey: "menu-image", contentMode: .fill)

        #expect(view.url == url)
        #expect(view.cacheKey == "menu-image")
        #expect(view.contentMode == .fill)
    }

    @Test @MainActor
    func acceptsMissingURLAndCacheKey() {
        let view = CachedAsyncImage(url: nil, cacheKey: nil, contentMode: .fit)

        #expect(view.url == nil)
        #expect(view.cacheKey == nil)
        #expect(view.contentMode == .fit)
    }
}
