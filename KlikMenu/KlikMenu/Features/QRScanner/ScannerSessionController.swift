import AVFoundation
import Foundation

// Lifecycle requests are submitted on MainActor, in order, to the serial session
// queue. Session configuration and start/stop run only on that queue. The lock
// protects request generation and invalidation checks across both executors.
// The preview layer is retained and accessed only on MainActor. Invalidation
// prevents further submissions before the queue hands it back for detachment.
// @unchecked Sendable is required for this explicitly synchronized ownership.
nonisolated final class ScannerSessionController: @unchecked Sendable {
    private let session: AVCaptureSession
    private let output: AVCaptureMetadataOutput
    @MainActor private var previewLayer: AVCaptureVideoPreviewLayer?
    private let queue = DispatchQueue(label: "pl.klikmenu.qr.session")
    private var isConfigured = false
    private let requestLock = NSLock()
    private var requestGeneration = 0
    private var isInvalidated = false

    @MainActor init(session: AVCaptureSession, output: AVCaptureMetadataOutput, previewLayer: AVCaptureVideoPreviewLayer) {
        self.session = session
        self.output = output
        self.previewLayer = previewLayer
    }

    @MainActor func start(completion: @escaping @MainActor @Sendable (Result<Void, ScannerError>) -> Void) {
        requestLock.lock()
        guard !isInvalidated else {
            requestLock.unlock()
            return
        }
        requestGeneration += 1
        let request = requestGeneration
        requestLock.unlock()
        queue.async {
            guard self.isCurrent(request) else { return }
            do {
                if !self.isConfigured {
                    try self.configure()
                    self.isConfigured = true
                }
                guard self.isCurrent(request), !self.session.isInterrupted else { return }
                if !self.session.isRunning {
                    self.session.startRunning()
                }
                guard self.isCurrent(request) else { return }
                guard !self.session.isInterrupted else { return }
                // AVFoundation reports a failed start through runtimeErrorNotification.
                // Let that notification carry the underlying error, including media resets.
                guard self.session.isRunning else { return }
                self.deliver(.success(()), for: request, completion: completion)
            } catch let error as ScannerError {
                self.deliver(.failure(error), for: request, completion: completion)
            } catch {
                self.deliver(.failure(.runtimeError(error)), for: request, completion: completion)
            }
        }
    }

    private func deliver(
        _ result: Result<Void, ScannerError>,
        for request: Int,
        completion: @escaping @MainActor @Sendable (Result<Void, ScannerError>) -> Void
    ) {
        DispatchQueue.main.async {
            guard self.isCurrent(request) else { return }
            completion(result)
        }
    }

    private func configure() throws {
        guard let device = AVCaptureDevice.default(for: .video) else { throw ScannerError.cameraUnavailable }
        let input: AVCaptureDeviceInput
        do {
            input = try AVCaptureDeviceInput(device: device)
        } catch {
            throw ScannerError.inputCreationFailed(error)
        }

        session.beginConfiguration()
        var addedInput = false
        var addedOutput = false
        var succeeded = false
        defer {
            if !succeeded {
                if addedOutput { session.removeOutput(output) }
                if addedInput { session.removeInput(input) }
            }
            session.commitConfiguration()
        }
        if session.canSetSessionPreset(.high) { session.sessionPreset = .high }
        guard session.canAddInput(input) else { throw ScannerError.cannotAddInput }
        session.addInput(input)
        addedInput = true
        guard session.canAddOutput(output) else { throw ScannerError.cannotAddOutput }
        session.addOutput(output)
        addedOutput = true
        guard output.availableMetadataObjectTypes.contains(.qr) else { throw ScannerError.qrScanningUnsupported }
        output.metadataObjectTypes = [.qr]
        succeeded = true
    }

    private func isCurrent(_ request: Int) -> Bool {
        requestLock.lock()
        defer { requestLock.unlock() }
        return !isInvalidated && request == requestGeneration
    }

    @MainActor func stop() {
        requestLock.lock()
        guard !isInvalidated else {
            requestLock.unlock()
            return
        }
        requestGeneration += 1
        requestLock.unlock()
        queue.async {
            // This also cancels a start request preserved by an interruption.
            if self.isConfigured { self.session.stopRunning() }
        }
    }

    @MainActor func invalidate(completion: @escaping @MainActor @Sendable () -> Void = {}) {
        requestLock.lock()
        guard !isInvalidated else {
            requestLock.unlock()
            return
        }
        isInvalidated = true
        requestGeneration += 1
        requestLock.unlock()

        // MainActor serializes submissions, so this runs after every previously
        // submitted operation and no later lifecycle operation can be submitted.
        queue.async {
            if self.isConfigured { self.session.stopRunning() }
            self.output.setMetadataObjectsDelegate(nil, queue: nil)
            DispatchQueue.main.async {
                self.previewLayer?.session = nil
                self.previewLayer?.removeFromSuperlayer()
                self.previewLayer = nil
                completion()
            }
        }
    }
}
