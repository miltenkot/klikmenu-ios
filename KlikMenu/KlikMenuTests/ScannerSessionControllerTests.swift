import AVFoundation
import Testing
@testable import KlikMenu

@MainActor
struct ScannerSessionControllerTests {
    @Test func invalidationDetachesPreviewAndRejectsStaleRequests() async {
        let session = AVCaptureSession()
        let output = AVCaptureMetadataOutput()
        let preview = AVCaptureVideoPreviewLayer(session: session)
        let delegate = ScannerViewController(nibName: nil, bundle: nil)
        output.setMetadataObjectsDelegate(delegate, queue: .main)
        let controller = ScannerSessionController(session: session, output: output, previewLayer: preview)
        var callbackCount = 0

        controller.start { _ in callbackCount += 1 }
        controller.stop()
        controller.start { _ in callbackCount += 1 }

        await withCheckedContinuation { continuation in
            controller.invalidate {
                #expect(preview.session == nil)
                #expect(output.metadataObjectsDelegate == nil)
                continuation.resume()
            }
            controller.invalidate()
            controller.start { _ in callbackCount += 1 }
            controller.stop()
        }

        #expect(callbackCount == 0)
        #expect(preview.session == nil)
    }
}
