import AVFoundation
import StrengthHudCore
import SwiftUI

/// Zero-dependency native iOS QR camera scanner for pairing with Garmin Watch QR codes.
struct QRCodeScannerSheet: View {
    let onCodeScanned: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var cameraError: String? = nil

    var body: some View {
        NavigationStack {
            ZStack {
                if let err = cameraError {
                    VStack(spacing: 12) {
                        Image(systemName: "camera.fill")
                            .font(.largeTitle)
                            .foregroundColor(.orange)
                        Text(err)
                            .multilineTextAlignment(.center)
                            .foregroundColor(.secondary)
                            .padding(.horizontal)
                    }
                } else {
                    QRCameraPreview(
                        onCode: { raw in
                            if let code = CloudSyncClient.extractPairCode(from: raw) {
                                onCodeScanned(code)
                                dismiss()
                            }
                        },
                        onError: { msg in
                            cameraError = msg
                        }
                    )
                    .ignoresSafeArea()

                    // Targeting reticle overlay
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color.cyan, lineWidth: 3)
                        .frame(width: 220, height: 220)
                }
            }
            .navigationTitle("QR")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(LocalizedStringKey("editor.cancel")) { dismiss() }
                }
            }
        }
    }
}

private struct QRCameraPreview: UIViewControllerRepresentable {
    let onCode: (String) -> Void
    let onError: (String) -> Void

    func makeUIViewController(context: Context) -> QRScannerViewController {
        let vc = QRScannerViewController()
        vc.onCode = onCode
        vc.onError = onError
        return vc
    }

    func updateUIViewController(_ uiViewController: QRScannerViewController, context: Context) {}
}

private final class QRScannerViewController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    var onCode: ((String) -> Void)?
    var onError: ((String) -> Void)?

    private let session = AVCaptureSession()
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private var didEmit = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else {
            onError?("Camera unavailable on this device.")
            return
        }
        session.addInput(input)

        let output = AVCaptureMetadataOutput()
        guard session.canAddOutput(output) else {
            onError?("Unable to initialize QR metadata output.")
            return
        }
        session.addOutput(output)
        output.setMetadataObjectsDelegate(self, queue: DispatchQueue.main)
        output.metadataObjectTypes = [.qr]

        let preview = AVCaptureVideoPreviewLayer(session: session)
        preview.frame = view.layer.bounds
        preview.videoGravity = .resizeAspectFill
        view.layer.addSublayer(preview)
        previewLayer = preview

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            self?.session.startRunning()
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.layer.bounds
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if session.isRunning {
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                self?.session.stopRunning()
            }
        }
    }

    func metadataOutput(
        _ output: AVCaptureMetadataOutput,
        didOutput metadataObjects: [AVMetadataObject],
        from connection: AVCaptureConnection
    ) {
        guard !didEmit,
              let readable = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
              let raw = readable.stringValue else { return }
        if CloudSyncClient.extractPairCode(from: raw) != nil {
            didEmit = true
            session.stopRunning()
            onCode?(raw)
        }
    }
}
