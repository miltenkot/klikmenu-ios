import AVFoundation
import KlikMenuCore
import SwiftUI
import UIKit

struct QRScannerScreen: View {
    @Environment(\.scenePhase) private var scenePhase

    @Binding var route: RestaurantMenuRoute?
    @Binding var scannerResetID: UUID
    @Binding var lastRejectedCode: String?

    @State private var cameraAuthorized = false
    @State private var permissionDenied = false
    @State private var cameraFailed = false
    @State private var isResolvingCode = false
    @State private var lastInvalidAnnouncementTime: TimeInterval?
    #if targetEnvironment(simulator)
    @State private var simulatorMenuSlug = "burger-klik"

    private var simulatorMenuURL: URL? {
        let slug = simulatorMenuSlug.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !slug.isEmpty else { return nil }
        let url = URL(string: "https://app.klikmenu.pl/menu")?
            .appendingPathComponent(slug)
        guard let url, RestaurantMenuInvocation.route(from: url) != nil else { return nil }
        return url
    }
    #endif

    var body: some View {
        ZStack {
            if cameraAuthorized {
                QRScannerView(isSceneActive: scenePhase == .active, onCode: handleScannedCode, onError: handleScannerError)
                    .id(scannerResetID)
                    .ignoresSafeArea()
                    .accessibilityHidden(true)
            } else {
                Color.black.ignoresSafeArea()
            }

            VStack {
                Text("KLIKMENU")
                    .font(.caption.weight(.bold))
                    .tracking(2)
                    .foregroundStyle(.white.opacity(0.85))
                    .padding(.top, 24)
                    .accessibilityLabel(Text("KlikMenu"))

                Spacer()

                ZStack {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .strokeBorder(.white.opacity(0.9), lineWidth: 3)
                        .accessibilityHidden(true)

                    #if targetEnvironment(simulator)
                    VStack(spacing: 16) {
                        TextField(text: $simulatorMenuSlug) {
                            Text(verbatim: "Slug menu")
                        }
                        .textFieldStyle(.roundedBorder)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .accessibilityLabel(Text(verbatim: "Slug menu"))
                        .accessibilityIdentifier("simulatorMenuSlugField")

                        Button {
                            guard route == nil, let url = simulatorMenuURL else { return }
                            _ = handleScannedCode(url.absoluteString)
                        } label: {
                            Text(verbatim: "pobierz menu")
                                .font(.headline)
                                .padding(.horizontal, 12)
                                .frame(minHeight: 44)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Color.klikAccent)
                        .disabled(isResolvingCode || simulatorMenuURL == nil)
                        .accessibilityIdentifier("simulatorLoadMenuButton")
                    }
                    .padding(20)
                    #endif
                }
                .frame(width: 240, height: 240)

                Text(cameraFailed
                     ? LocalizedStringKey("Nie udało się uruchomić kamery. Spróbuj ponownie.")
                     : LocalizedStringKey("Wyceluj w kod QR"))
                    .font(.headline)
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .padding()
                    .accessibilityAddTraits(.isHeader)

                if cameraFailed {
                    Button("Spróbuj ponownie") {
                        cameraFailed = false
                        scannerResetID = UUID()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color.klikAccent)
                    .frame(minHeight: 44)
                }

                if permissionDenied {
                    CameraPermissionPrompt(openSettings: openSettings)
                }

                Spacer(minLength: 24)
            }
            .padding()

            if isResolvingCode {
                QRScannerLoadingOverlay()
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Skaner kodów QR menu KlikMenu"))
        #if !targetEnvironment(simulator)
        .task {
            await updateCameraAccess(requestIfNeeded: true)
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task {
                await updateCameraAccess(requestIfNeeded: false)
            }
        }
        #endif
        .onChange(of: scannerResetID) { _, _ in
            isResolvingCode = false
        }
        .onChange(of: route) { _, newRoute in
            if newRoute == nil { isResolvingCode = false }
        }
        .onChange(of: permissionDenied) { _, isDenied in
            if isDenied {
                announce("Brak dostępu do kamery. Otwórz Ustawienia, aby włączyć skanowanie kodów QR.")
            }
        }
    }

    private func handleScannedCode(_ code: String) -> Bool {
        guard route == nil, !isResolvingCode else { return false }
        guard let parsed = RestaurantMenuInvocation.route(from: code) else {
            guard code != lastRejectedCode else { return false }
            lastRejectedCode = code
            let now = ProcessInfo.processInfo.systemUptime
            if lastInvalidAnnouncementTime.map({ now - $0 >= 3 }) ?? true {
                lastInvalidAnnouncementTime = now
                announce("Nie rozpoznano kodu QR. Spróbuj ponownie.")
            }
            return false
        }
        isResolvingCode = true
        announce("Wykryto kod QR. Wczytywanie menu.")
        route = parsed
        return true
    }

    private func handleScannerError(_ error: ScannerError) {
        isResolvingCode = false
        switch error {
        case .permissionDenied, .permissionRestricted:
            cameraAuthorized = false
            cameraFailed = false
            permissionDenied = true
        default:
            cameraFailed = true
            announce("Nie udało się uruchomić kamery. Spróbuj ponownie.")
        }
    }

    private func updateCameraAccess(requestIfNeeded: Bool) async {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            let wasAuthorized = cameraAuthorized
            cameraAuthorized = true
            permissionDenied = false
            if !wasAuthorized {
                cameraFailed = false
                isResolvingCode = false
                scannerResetID = UUID()
            }
        case .notDetermined:
            guard requestIfNeeded else {
                cameraAuthorized = false
                permissionDenied = false
                isResolvingCode = false
                return
            }
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            guard !Task.isCancelled else { return }
            cameraAuthorized = granted
            permissionDenied = !granted
            if !granted {
                isResolvingCode = false
            }
        default:
            cameraAuthorized = false
            permissionDenied = true
            isResolvingCode = false
        }
    }

    private func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    private func announce(_ message: String.LocalizationValue) {
        UIAccessibility.post(
            notification: .announcement,
            argument: String(localized: message)
        )
    }
}

private struct QRScannerLoadingOverlay: View {
    var body: some View {
        ZStack {
            Color.black.opacity(0.35)
                .ignoresSafeArea()

            VStack(spacing: 12) {
                ProgressView()
                    .tint(.white)
                Text("Wczytywanie menu…")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("Wczytywanie menu…"))
    }
}

private struct CameraPermissionPrompt: View {
    let openSettings: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Text("Brak dostępu do kamery. Włącz go w Ustawieniach, aby skanować kody QR.")
                .font(.subheadline)
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
            Button("Otwórz Ustawienia", action: openSettings)
                .buttonStyle(.borderedProminent)
                .tint(Color.klikAccent)
                .frame(minHeight: 44)
        }
        .padding()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Brak dostępu do kamery"))
    }
}
