#if DEBUG
import Foundation
import Testing
import KlikMenuCore
@testable import KlikMenu

@Suite struct UITestImageURLProtocolTests {
    final class CancellingClient: NSObject, URLProtocolClient, @unchecked Sendable {
        var deliveredData = false
        var finished = false

        func urlProtocol(_ protocol: URLProtocol, didReceive response: URLResponse, cacheStoragePolicy: URLCache.StoragePolicy) {
            `protocol`.stopLoading()
        }
        func urlProtocol(_ protocol: URLProtocol, didLoad data: Data) { deliveredData = true }
        func urlProtocolDidFinishLoading(_ protocol: URLProtocol) { finished = true }
        func urlProtocol(_ protocol: URLProtocol, didFailWithError error: any Error) {}
        func urlProtocol(_ protocol: URLProtocol, wasRedirectedTo request: URLRequest, redirectResponse: URLResponse) {}
        func urlProtocol(_ protocol: URLProtocol, cachedResponseIsValid cachedResponse: CachedURLResponse) {}
        func urlProtocol(_ protocol: URLProtocol, didReceive challenge: URLAuthenticationChallenge) {}
        func urlProtocol(_ protocol: URLProtocol, didCancel challenge: URLAuthenticationChallenge) {}
    }

    @Test func cancellationStopsFurtherCallbacks() throws {
        let url = try #require(URL(string: "https://images.ui-test.invalid/invalid.png"))
        let client = CancellingClient()
        let imageProtocol = UITestImageURLProtocol(request: URLRequest(url: url), cachedResponse: nil, client: client)
        imageProtocol.startLoading()
        #expect(!client.deliveredData)
        #expect(!client.finished)
    }

    private func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [UITestImageURLProtocol.self]
        configuration.urlCache = nil
        return URLSession(configuration: configuration)
    }

    @Test func mapsFixtureURLsAndMIMETypes() throws {
        for fixture in UITestImageFixtures.Fixture.allCases {
            let url = try #require(fixture.url)
            #expect(UITestImageFixtures.fixture(for: url) == fixture)
            #expect(fixture.mimeType == (fixture.rawValue.hasSuffix(".png") ? "image/png" : "image/jpeg"))
        }
        let foreignURL = try #require(URL(string: "https://example.com/menu-item-soup.png"))
        #expect(UITestImageFixtures.fixture(for: foreignURL) == nil)
        #expect(!UITestImageURLProtocol.canInit(with: URLRequest(url: foreignURL)))
        let unknownURL = try #require(URL(string: "https://images.ui-test.invalid/unknown.png"))
        #expect(UITestImageURLProtocol.canInit(with: URLRequest(url: unknownURL)))
        #expect(UITestImageFixtures.fixture(for: unknownURL) == nil)
    }

    @Test(arguments: [
        ("/unknown.png", 404, "text/plain"),
        ("/http-error", 503, "text/plain"),
        ("/invalid.png", 200, "image/png")
    ])
    func returnsDeterministicResponses(path: String, expectedStatus: Int, mimeType: String) async throws {
        let session = makeSession()
        defer { session.invalidateAndCancel() }
        let url = try #require(URL(string: "https://images.ui-test.invalid\(path)"))
        let (data, response) = try await session.data(from: url)
        let http = try #require(response as? HTTPURLResponse)
        #expect(http.statusCode == expectedStatus)
        #expect(http.mimeType == mimeType)
        #expect(!data.isEmpty)
    }

    @Test(arguments: ["/invalid.png", "/http-error", "/unknown.png"])
    func loaderRejectsInvalidDataAndHTTPFailures(path: String) async throws {
        let session = makeSession()
        defer { session.invalidateAndCancel() }
        let cache = URLCache(memoryCapacity: 1_000_000, diskCapacity: 0)
        let loader = CachedImageLoader(session: session, urlCache: cache)
        let url = try #require(URL(string: "https://images.ui-test.invalid\(path)"))
        await #expect(throws: ImageLoadError.invalidResponse) {
            try await loader.load(url: url, cacheKey: path)
        }
    }

    @Test(.enabled(if: UITestImageFixtures.Fixture.allCases.contains { UITestImageFixtures.resourceURL(for: $0) == nil }))
    func missingFixtureGivesDiagnostic() async throws {
        let missing = try #require(UITestImageFixtures.Fixture.allCases.first {
            UITestImageFixtures.resourceURL(for: $0) == nil
        }, "All image fixtures are present; no missing fixture is available to test.")
        let session = makeSession()
        defer { session.invalidateAndCancel() }
        let (data, response) = try await session.data(from: try #require(missing.url))
        #expect((response as? HTTPURLResponse)?.statusCode == 404)
        let message = try #require(String(data: data, encoding: .utf8))
        #expect(message.contains(missing.rawValue))
        #expect(message.contains("UITestSupport/Fixtures/Images"))
    }

    @Test(.enabled(if: UITestImageFixtures.Fixture.allCases.allSatisfy { UITestImageFixtures.resourceURL(for: $0) != nil }),
          arguments: UITestImageFixtures.Fixture.allCases)
    func servesFixtureAndCachesDecodedImage(fixture: UITestImageFixtures.Fixture) async throws {
        let file = try #require(UITestImageFixtures.resourceURL(for: fixture))
        let session = makeSession()
        defer { session.invalidateAndCancel() }
        let url = try #require(fixture.url)
        let (data, response) = try await session.data(from: url)
        #expect((response as? HTTPURLResponse)?.statusCode == 200)
        #expect(response.mimeType == fixture.mimeType)
        #expect(data == (try Data(contentsOf: file)))

        let cache = URLCache(memoryCapacity: 200_000_000, diskCapacity: 0)
        let loader = CachedImageLoader(session: session, urlCache: cache)
        #expect(try await loader.load(url: url, cacheKey: fixture.rawValue) == data)
        let cacheURL = try #require(URL(string: "https://image-cache.klikmenu.app/\(fixture.rawValue)"))
        let cacheRequest = URLRequest(url: cacheURL, cachePolicy: .returnCacheDataElseLoad)
        _ = try #require(cache.cachedResponse(for: cacheRequest), "Image was not stored in the cache")
        session.invalidateAndCancel()
        #expect(try await loader.load(url: url, cacheKey: fixture.rawValue) == data)
    }

}
#endif
