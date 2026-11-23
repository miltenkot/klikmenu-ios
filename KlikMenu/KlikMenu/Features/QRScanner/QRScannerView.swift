import SwiftUI

struct QRScannerView: UIViewControllerRepresentable {
    let isSceneActive: Bool
    let onCode: (String) -> Bool
    let onError: (ScannerError) -> Void

    func makeUIViewController(context: Context) -> ScannerViewController {
        let controller = ScannerViewController()
        updateUIViewController(controller, context: context)
        return controller
    }

    func updateUIViewController(_ controller: ScannerViewController, context: Context) {
        controller.onCode = onCode
        controller.onError = onError
        controller.setSceneActive(isSceneActive)
    }

    static func dismantleUIViewController(_ controller: ScannerViewController, coordinator: ()) {
        controller.invalidate()
    }
}
