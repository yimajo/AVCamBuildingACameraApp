/*
See the LICENSE.txt file for this sample's licensing information.

Abstract:
An object that monitors camera rotation to keep the preview and captured media horizon-level.
*/

import AVFoundation

/// An object that monitors rotation of the selected camera to keep the preview
/// and captured media horizon-level.
///
/// `AVCaptureDevice.RotationCoordinator` calculates the preview angle from the
/// position of a layer in a view hierarchy, and delivers its updates on the main
/// queue, so this object runs on the main actor. It applies the preview angle to
/// the preview layer itself, and provides the capture angle as an asynchronous
/// sequence that `CaptureService` consumes. Monitoring starts as soon as a device
/// is available, and starts over if a preview layer arrives later.
@MainActor
final class RotationObserver {

    /// An asynchronous sequence of the angles to apply to the video connection
    /// of each capture output.
    ///
    /// Iterate this sequence from a single task, which applies the angles in the
    /// order the coordinator provides them.
    nonisolated let captureAngles: AsyncStream<CGFloat>
    nonisolated private let continuation: AsyncStream<CGFloat>.Continuation

    // An object that provides the horizon-level angles for the current device
    // and preview layer.
    private var coordinator: AVCaptureDevice.RotationCoordinator?
    private var observations = [NSKeyValueObservation]()

    // The camera to monitor, and the layer that displays its preview.
    private var device: AVCaptureDevice?
    private weak var previewLayer: AVCaptureVideoPreviewLayer?

    nonisolated init() {
        // Retain only the most recent angle.
        let (captureAngles, continuation) = AsyncStream<CGFloat>.makeStream(
            bufferingPolicy: .bufferingNewest(1))
        self.captureAngles = captureAngles
        self.continuation = continuation
    }

    deinit {
        continuation.finish()
    }

    // MARK: - Monitoring rotation

    /// Sets the device to monitor for rotation changes.
    func setDevice(_ device: AVCaptureDevice) {
        self.device = device
        startObserving()
    }

    /// Sets the layer that displays the camera's video preview.
    ///
    /// A coordinator created without a preview layer never reports a preview
    /// angle, even after one becomes available, so this method creates a new
    /// coordinator for the current device. The app also calls this when the layer
    /// joins a window, which is the point at which a coordinator can measure the
    /// layer's position in a view hierarchy.
    func setPreviewLayer(_ previewLayer: AVCaptureVideoPreviewLayer) {
        self.previewLayer = previewLayer
        startObserving()
    }

    // Creates a coordinator for the current device and preview layer, and
    // monitors the angles it provides.
    //
    // A coordinator provides an angle of 0° for horizon-level preview until a
    // layer is available and in a view hierarchy, but it provides the angle for
    // horizon-level capture either way. Creating one as soon as a device is
    // available means an app that captures without showing a preview still
    // rotates the media it captures.
    private func startObserving() {
        guard let device else { return }

        // Cancel the previous observations so that an angle for the previous
        // device can't arrive after the angles for this one.
        for observation in observations {
            observation.invalidate()
        }
        observations.removeAll()

        let coordinator = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: previewLayer)
        self.coordinator = coordinator

        // Set the initial angles for the preview and the capture outputs.
        update(previewAngle: coordinator.videoRotationAngleForHorizonLevelPreview)
        update(captureAngle: coordinator.videoRotationAngleForHorizonLevelCapture)

        // Monitor future changes to both angles.
        observe(\.videoRotationAngleForHorizonLevelPreview, of: coordinator) { [weak self] angle in
            self?.update(previewAngle: angle)
        }
        observe(\.videoRotationAngleForHorizonLevelCapture, of: coordinator) { [weak self] angle in
            self?.update(captureAngle: angle)
        }
    }

    // Monitors one of a coordinator's angles, applying each new value on the
    // main queue, where a coordinator delivers its updates.
    private func observe(
        _ keyPath: KeyPath<AVCaptureDevice.RotationCoordinator, CGFloat>,
        of coordinator: AVCaptureDevice.RotationCoordinator,
        apply: @escaping @MainActor (CGFloat) -> Void
    ) {
        observations.append(
            coordinator.observe(keyPath, options: .new) { _, change in
                guard let angle = change.newValue else { return }
                MainActor.assumeIsolated { apply(angle) }
            }
        )
    }

    // MARK: - Applying angles

    // Rotates the camera preview.
    private func update(previewAngle angle: CGFloat) {
        previewLayer?.connection?.videoRotationAngle = angle
    }

    // Provides the angle to the capture service, which applies it to its output
    // connections.
    private func update(captureAngle angle: CGFloat) {
        continuation.yield(angle)
    }
}
