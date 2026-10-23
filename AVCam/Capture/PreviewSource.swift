/*
See the LICENSE.txt file for this sample's licensing information.

Abstract:
The connection between the capture session and the view that presents its video.
*/

@preconcurrency import AVFoundation

/// A protocol that enables a preview source to connect to a preview target.
///
/// The app provides an instance of this type to the view tier so it can connect
/// the capture session to the `VideoView` view, which keeps the rest of the
/// capture objects out of the UI layer.
protocol PreviewSource: Sendable {
    // Connects a preview destination to this source.
    @MainActor func connect(to target: PreviewTarget)
}

/// A protocol that passes the app's capture session to the `CameraPreview` view,
/// and provides the layer that displays the preview.
protocol PreviewTarget {
    /// The layer that displays the camera's video preview.
    var previewLayer: AVCaptureVideoPreviewLayer { get }
    // Sets the capture session on the destination.
    func setSession(_ session: AVCaptureSession)
}

/// The app's default `PreviewSource` implementation.
///
/// The capture service creates this object off the main actor, so the type is
/// `nonisolated`. Only `connect(to:)` is main-actor isolated, because it touches a
/// view's layer.
nonisolated struct DefaultPreviewSource: PreviewSource {

    private let session: AVCaptureSession
    private let rotationObserver: RotationObserver

    init(session: AVCaptureSession, rotationObserver: RotationObserver) {
        self.session = session
        self.rotationObserver = rotationObserver
    }

    @MainActor func connect(to target: PreviewTarget) {
        target.setSession(session)
        // Provide the layer to the rotation observer, which starts observing it.
        rotationObserver.setPreviewLayer(target.previewLayer)
    }
}
