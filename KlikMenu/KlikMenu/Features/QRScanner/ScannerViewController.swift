import AVFoundation
import UIKit

nonisolated enum ScannerError: Error, Sendable {
    case permissionDenied
    case permissionRestricted
    case cameraUnavailable
    case inputCreationFailed(any Error)
    case cannotAddInput
    case cannotAddOutput
    case qrScanningUnsupported
    case runtimeError(any Error)
}

@MainActor
final class ScannerViewController: UIViewController {
    var onCode: ((String) -> Bool)?
    var onError: ((ScannerError) -> Void)?

    private let session = AVCaptureSession()
    private var sessionController: ScannerSessionController?
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private var rotationCoordinator: AVCaptureDevice.RotationCoordinator?
    private var rotationObservation: NSKeyValueObservation?
    private var isActive = false
    private var isInvalidated = false
    private var hasHandledCode = false
    private var generation = 0
    private var isSceneActive = false
    private var isInterrupted = false
    private var hasReportedError = false
    private var pendingError: ScannerError?
    private var mediaResetRecoveryAttempted = false

    override func viewDidLoad() {
        super.viewDidLoad()
        guard !isInvalidated else { return }
        view.backgroundColor = .black
        let preview = AVCaptureVideoPreviewLayer(session: session)
        preview.videoGravity = .resizeAspectFill
        view.layer.insertSublayer(preview, at: 0)
        previewLayer = preview

        let output = AVCaptureMetadataOutput()
        output.setMetadataObjectsDelegate(self, queue: .main)
        sessionController = ScannerSessionController(session: session, output: output, previewLayer: preview)

        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(sessionRuntimeError(_:)), name: AVCaptureSession.runtimeErrorNotification, object: session)
        center.addObserver(self, selector: #selector(sessionInterrupted), name: AVCaptureSession.wasInterruptedNotification, object: session)
        center.addObserver(self, selector: #selector(sessionInterruptionEnded), name: AVCaptureSession.interruptionEndedNotification, object: session)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        guard !isInvalidated else { return }
        isActive = true
        hasHandledCode = false
        mediaResetRecoveryAttempted = false
        isInterrupted = false
        generation += 1
        if hasReportedError {
            deliverPendingError()
        } else {
            requestAndStart()
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        isActive = false
        generation += 1
        sessionController?.stop()
    }

    private func requestAndStart() {
        guard isActive, isSceneActive, !isInterrupted, !hasHandledCode, !hasReportedError else { return }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            break
        case .restricted:
            reportError(.permissionRestricted)
            return
        default:
            reportError(.permissionDenied)
            return
        }
        let currentGeneration = generation
        sessionController?.start { [weak self] result in
            guard let self, self.isActive, self.isSceneActive, !self.isInterrupted,
                  self.generation == currentGeneration, !self.hasHandledCode, !self.hasReportedError else { return }
            switch result {
            case .success:
                self.configureRotation()
            case .failure(let error):
                self.reportError(error)
            }
        }
    }

    private func configureRotation() {
        guard rotationCoordinator == nil, let previewLayer,
              let device = AVCaptureDevice.default(for: .video) else { return }
        let coordinator = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: previewLayer)
        rotationCoordinator = coordinator
        applyRotation(coordinator.videoRotationAngleForHorizonLevelPreview)
        rotationObservation = coordinator.observe(\.videoRotationAngleForHorizonLevelPreview, options: .new) { [weak self] _, change in
            guard let angle = change.newValue else { return }
            // RotationCoordinator delivers preview angle changes on the main queue.
            MainActor.assumeIsolated { self?.applyRotation(angle) }
        }
    }

    private func applyRotation(_ angle: CGFloat) {
        guard let connection = previewLayer?.connection, connection.isVideoRotationAngleSupported(angle) else { return }
        connection.videoRotationAngle = angle
    }

    func setSceneActive(_ active: Bool) {
        guard !isInvalidated, isSceneActive != active else { return }
        isSceneActive = active
        if active {
            requestAndStart()
        } else {
            if !hasReportedError { generation += 1 }
            sessionController?.stop()
        }
    }

    func invalidate() {
        guard !isInvalidated else { return }
        isInvalidated = true
        isActive = false
        generation += 1
        onCode = nil
        onError = nil
        pendingError = nil
        NotificationCenter.default.removeObserver(self)
        rotationObservation?.invalidate()
        rotationObservation = nil
        rotationCoordinator = nil
        sessionController?.invalidate { [weak self] in
            self?.sessionController = nil
            self?.previewLayer = nil
        }
    }

    private func reportError(_ error: ScannerError) {
        guard isActive, !hasHandledCode, !hasReportedError else { return }
        hasReportedError = true
        generation += 1
        sessionController?.stop()
        pendingError = error
        deliverPendingError()
    }

    private func deliverPendingError() {
        let errorGeneration = generation
        DispatchQueue.main.async { [weak self] in
            guard let self, self.isActive, self.generation == errorGeneration,
                  let error = self.pendingError else { return }
            self.pendingError = nil
            self.onError?(error)
        }
    }

    @objc nonisolated private func sessionInterrupted() {
        Task { @MainActor [weak self] in
            guard let self, self.isActive else { return }
            self.isInterrupted = true
        }
    }

    @objc nonisolated private func sessionInterruptionEnded() {
        Task { @MainActor [weak self] in
            guard let self, !self.isInvalidated else { return }
            self.isInterrupted = false
            self.requestAndStart()
        }
    }

    @objc nonisolated private func sessionRuntimeError(_ notification: Notification) {
        guard let error = notification.userInfo?[AVCaptureSessionErrorKey] as? NSError else { return }
        Task { @MainActor [weak self] in
            guard let self, self.isActive, self.isSceneActive, !self.hasHandledCode else { return }
            if error.domain == AVFoundationErrorDomain && error.code == AVError.mediaServicesWereReset.rawValue,
               !self.mediaResetRecoveryAttempted {
                self.mediaResetRecoveryAttempted = true
                self.requestAndStart()
            } else {
                self.reportError(.runtimeError(error))
            }
        }
    }

    fileprivate func handleCodes(_ values: [String]) {
        for value in values {
            guard isActive, isSceneActive, !isInterrupted, !hasHandledCode, !hasReportedError else { return }
            guard onCode?(value) == true else { continue }
            hasHandledCode = true
            generation += 1
            sessionController?.stop()
            return
        }
    }
}

extension ScannerViewController: AVCaptureMetadataOutputObjectsDelegate {
    nonisolated func metadataOutput(
        _ output: AVCaptureMetadataOutput,
        didOutput metadataObjects: [AVMetadataObject],
        from connection: AVCaptureConnection
    ) {
        let values = metadataObjects.compactMap { object -> String? in
            guard let code = object as? AVMetadataMachineReadableCodeObject, code.type == .qr,
                  let value = code.stringValue,
                  !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
            return value
        }
        // The delegate is registered with the main queue.
        MainActor.assumeIsolated { handleCodes(values) }
    }
}

