@preconcurrency import AVFoundation
import SwiftUI
import UIKit

/// Whether Binnacle may use the camera. It's asked only when someone taps
/// Scan a code, never before.
enum CameraAccess: Equatable {
    case granted, denied, undetermined

    static var now: CameraAccess {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: return .granted
        case .notDetermined: return .undetermined
        default: return .denied
        }
    }

    /// Asks once; true if allowed.
    static func ask() async -> Bool {
        await AVCaptureDevice.requestAccess(for: .video)
    }
}

/// The camera, reading QR codes only, for bringing aboard (AVFoundation's
/// metadata output, lighter and quicker to start than VisionKit's scanner;
/// a default). It runs only while it's on screen. Each distinct code it
/// reads is handed on once.
struct CodeScanner: UIViewRepresentable {
    var onRead: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onRead: onRead) }

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        context.coordinator.attach(to: view)
        return view
    }

    func updateUIView(_ view: PreviewView, context: Context) {
        context.coordinator.onRead = onRead
    }

    static func dismantleUIView(_ view: PreviewView, coordinator: Coordinator) {
        coordinator.stop()
    }

    /// A view whose layer is the camera's preview.
    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer? { layer as? AVCaptureVideoPreviewLayer }
    }

    @MainActor
    final class Coordinator: NSObject, AVCaptureMetadataOutputObjectsDelegate {
        var onRead: (String) -> Void
        private let session = AVCaptureSession()
        /// Starting and stopping a session blocks, so it's done off the main thread.
        private let queue = DispatchQueue(label: "binnacle.scanner")
        private var read: Set<String> = []

        init(onRead: @escaping (String) -> Void) {
            self.onRead = onRead
        }

        /// The preview takes the session at once; the camera is found, the
        /// session set up and started on the scanner's queue, as Apple's AVCam
        /// does, so opening the camera never holds up the sheet.
        func attach(to view: PreviewView) {
            view.previewLayer?.session = session
            view.previewLayer?.videoGravity = .resizeAspectFill
            let held = HeldSession(session, delegate: self)
            queue.async { held.configureAndStart() }
        }

        func stop() {
            let held = HeldSession(session, delegate: nil)
            queue.async { held.session.stopRunning() }
        }

        nonisolated func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject],
                                        from connection: AVCaptureConnection) {
            let texts = metadataObjects.compactMap { ($0 as? AVMetadataMachineReadableCodeObject)?.stringValue }
            // The delegate's queue is the main queue (`attach(to:)`).
            MainActor.assumeIsolated {
                for text in texts where !read.contains(text) {
                    read.insert(text)
                    onRead(text)
                }
            }
        }
    }
}

/// The session handed to the scanner's queue to set up, start or stop. The
/// session is only ever configured, started and stopped there, one call at a
/// time; the delegate is only handed to the output, which calls it on the main queue.
private final class HeldSession: @unchecked Sendable {
    let session: AVCaptureSession
    private let delegate: (any AVCaptureMetadataOutputObjectsDelegate)?

    init(_ session: AVCaptureSession, delegate: (any AVCaptureMetadataOutputObjectsDelegate)?) {
        self.session = session
        self.delegate = delegate
    }

    /// The camera in, the QR reader out, then running. Nothing, if there's no camera.
    func configureAndStart() {
        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device) else { return }
        session.beginConfiguration()
        guard session.canAddInput(input) else {
            session.commitConfiguration()
            return
        }
        session.addInput(input)
        let output = AVCaptureMetadataOutput()
        guard session.canAddOutput(output) else {
            session.commitConfiguration()
            return
        }
        session.addOutput(output)
        // Called on the main queue, so the delegate can hand on at once.
        output.setMetadataObjectsDelegate(delegate, queue: .main)
        output.metadataObjectTypes = [.qr]
        session.commitConfiguration()
        session.startRunning()
    }
}
