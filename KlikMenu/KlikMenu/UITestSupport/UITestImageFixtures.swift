#if DEBUG
import Foundation

nonisolated enum UITestImageFixtures {
    static let host = "images.ui-test.invalid"

    enum Fixture: String, CaseIterable {
        case hero = "restaurant-hero.png"
        case soup = "menu-item-soup.png"
        case pizza = "menu-item-pizza.png"

        var url: URL? {
            URL(string: "https://\(UITestImageFixtures.host)/\(rawValue)")
        }

        var mimeType: String {
            rawValue.hasSuffix(".png") ? "image/png" : "image/jpeg"
        }
    }

    static func fixture(for url: URL) -> Fixture? {
        guard url.scheme == "https", url.host == host, url.query == nil,
              url.path == "/\(url.lastPathComponent)" else { return nil }
        return Fixture(rawValue: url.lastPathComponent)
    }

    static func resourceURL(for fixture: Fixture, bundle: Bundle = .main) -> URL? {
        let name = fixture.rawValue as NSString
        return bundle.url(forResource: name.deletingPathExtension, withExtension: name.pathExtension)
    }

    static func diagnostic(for fixture: Fixture, bundle: Bundle = .main) -> String {
        "Missing UI test image fixture '\(fixture.rawValue)' in app resources at \(bundle.resourceURL?.path ?? bundle.bundlePath). Add it to KlikMenu/UITestSupport/Fixtures/Images/."
    }
}
#endif
