#if DEBUG
import Foundation

nonisolated final class UITestImageURLProtocol: URLProtocol, @unchecked Sendable {
    private let lock = NSRecursiveLock()
    private var cancelled = false

    override class func canInit(with request: URLRequest) -> Bool {
        request.url?.host == UITestImageFixtures.host
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        guard let url = request.url else { return }
        let status: Int
        let contentType: String
        let data: Data

        if url.path == "/http-error" {
            status = 503
            contentType = "text/plain"
            data = Data("Simulated image server error".utf8)
        } else if url.path == "/invalid.png" {
            status = 200
            contentType = "image/png"
            data = Data("Invalid image data".utf8)
        } else if let fixture = UITestImageFixtures.fixture(for: url) {
            if let file = UITestImageFixtures.resourceURL(for: fixture), let contents = try? Data(contentsOf: file) {
                status = 200
                contentType = fixture.mimeType
                data = contents
            } else {
                let message = UITestImageFixtures.diagnostic(for: fixture)
                NSLog("%@", message)
                status = 404
                contentType = "text/plain"
                data = Data(message.utf8)
            }
        } else {
            status = 404
            contentType = "text/plain"
            data = Data("Unknown UI test image fixture: \(url.absoluteString)".utf8)
        }

        guard let response = HTTPURLResponse(
            url: url, statusCode: status, httpVersion: "HTTP/1.1",
            headerFields: ["Content-Type": contentType, "Cache-Control": status == 200 ? "max-age=3600" : "no-store"]
        ) else { return }

        lock.lock()
        defer { lock.unlock() }
        guard !cancelled, let client else { return }
        client.urlProtocol(self, didReceive: response, cacheStoragePolicy: status == 200 ? .allowed : .notAllowed)
        guard !cancelled else { return }
        client.urlProtocol(self, didLoad: data)
        guard !cancelled else { return }
        client.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {
        lock.lock()
        cancelled = true
        lock.unlock()
    }
}
#endif
