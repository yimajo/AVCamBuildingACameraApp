/*
See the LICENSE.txt file for this sample's licensing information.

Abstract:
A view that presents a video preview of the captured content.
*/

import SwiftUI
@preconcurrency import AVFoundation

/// A view that presents a video preview of the captured content.
struct CameraPreview: UIViewRepresentable {

    private let source: PreviewSource
    private let captureMode: CaptureMode
    private let isSwitchingModes: Bool
    private let isSwitchingVideoDevices: Bool
    private let isBackgrounded: Bool
    private let isCompact: Bool

    init(source: PreviewSource,
         captureMode: CaptureMode,
         isSwitchingModes: Bool,
         isSwitchingVideoDevices: Bool,
         isBackgrounded: Bool,
         isCompact: Bool) {
        self.source = source
        self.captureMode = captureMode
        self.isSwitchingModes = isSwitchingModes
        self.isSwitchingVideoDevices = isSwitchingVideoDevices
        self.isBackgrounded = isBackgrounded
        self.isCompact = isCompact
    }

    func makeUIView(context: Context) -> Viewfinder {
        Viewfinder(source: source)
    }

    func updateUIView(_ viewfinder: Viewfinder, context: Context) {
        viewfinder.isCompact = isCompact
        viewfinder.setCaptureMode(captureMode, isSwitching: isSwitchingModes)
        viewfinder.setSwitchingVideoDevices(isSwitchingVideoDevices)
        viewfinder.setBackgrounded(isBackgrounded)
    }
}

/// A view that presents the camera's video, and covers it during a transition.
final class Viewfinder: UIView {

    private let videoView: VideoView

    private let coverView = UIVisualEffectView(effect: nil)
    private var coverAnimator: UIViewPropertyAnimator?
    private var transition: Transition?
    private var snapshotView: UIView?

    private var captureMode: CaptureMode?
    private let resizeDuration = 0.3

    var isCompact = false {
        didSet {
            guard isCompact != oldValue else { return }
            setNeedsLayout()
        }
    }

    init(source: PreviewSource) {
        videoView = VideoView(source: source)
        super.init(frame: .zero)
        backgroundColor = .black
        isOpaque = true
        coverView.isUserInteractionEnabled = false
        addSubview(videoView)
        addSubview(coverView)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setCaptureMode(_ captureMode: CaptureMode, isSwitching: Bool) {
        if self.captureMode == nil {
            self.captureMode = captureMode
            setNeedsLayout()
            return
        }

        if captureMode != self.captureMode {
            self.captureMode = captureMode
            presentCover(for: .modeChange)
            setNeedsLayout()
            UIView.animate(withDuration: resizeDuration, delay: 0, options: .curveEaseInOut) {
                self.layoutIfNeeded()
            }
        } else if !isSwitching {
            dismissCover(for: .modeChange)
        }
    }

    func setSwitchingVideoDevices(_ isSwitching: Bool) {
        if isSwitching {
            presentCover(for: .deviceChange)
        } else {
            dismissCover(for: .deviceChange)
        }
    }

    func setBackgrounded(_ isBackgrounded: Bool) {
        if isBackgrounded {
            presentCover(for: .background)
        } else {
            dismissCover(for: .background)
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let captureMode else { return }
        let rect = ViewfinderGeometry.rect(for: captureMode, in: bounds, isCompact: isCompact)
        videoView.frame = rect
        coverView.frame = rect
        snapshotView?.frame = rect
    }

    enum Transition {
        case modeChange
        case deviceChange
        case background

        var presentationDuration: TimeInterval {
            switch self {
            case .modeChange, .deviceChange: 0.5
            case .background: 0
            }
        }

        var dismissalDuration: TimeInterval {
            switch self {
            case .modeChange, .deviceChange: 0.4
            case .background: 0.3
            }
        }

        var effect: UIVisualEffect? {
            switch self {
            case .modeChange, .deviceChange: UIBlurEffect(style: .systemThinMaterialDark)
            case .background: nil
            }
        }
    }

    private func presentCover(for transition: Transition) {
        if self.transition == nil, transition.effect != nil {
            presentSnapshot()
        }
        self.transition = transition
        coverView.alpha = 1
        guard let effect = transition.effect else {
            coverAnimator?.stopAnimation(true)
            coverView.effect = nil
            coverView.backgroundColor = .black
            return
        }
        coverView.backgroundColor = .clear
        animateCover(to: effect, duration: transition.presentationDuration)
    }

    private func dismissCover(for transition: Transition) {
        guard self.transition == transition else { return }
        self.transition = nil
        guard transition.effect != nil else {
            UIView.animate(withDuration: transition.dismissalDuration) {
                self.coverView.alpha = 0
            }
            return
        }
        animateCover(to: nil, duration: transition.dismissalDuration)
        dismissSnapshot(duration: transition.dismissalDuration)
    }

    private func presentSnapshot() {
        snapshotView?.removeFromSuperview()
        guard let snapshot = videoView.snapshotView(afterScreenUpdates: false) else { return }
        snapshot.frame = videoView.frame
        snapshot.clipsToBounds = true
        snapshot.layer.contentsGravity = .resizeAspectFill
        insertSubview(snapshot, belowSubview: coverView)
        snapshotView = snapshot
    }

    private func dismissSnapshot(duration: TimeInterval) {
        guard let snapshot = snapshotView else { return }
        snapshotView = nil
        UIView.animate(withDuration: duration, delay: 0, options: .curveEaseInOut) {
            snapshot.alpha = 0
        } completion: { _ in
            snapshot.removeFromSuperview()
        }
    }

    private func animateCover(to effect: UIVisualEffect?, duration: TimeInterval) {
        coverAnimator?.stopAnimation(true)
        let animator = UIViewPropertyAnimator(duration: duration, curve: .easeInOut) {
            self.coverView.effect = effect
        }
        animator.startAnimation()
        coverAnimator = animator
    }
}

/// A view whose backing layer presents the camera's video.
class VideoView: UIView, PreviewTarget {

    // Use the preview layer as the view's backing layer.
    override class var layerClass: AnyClass {
        AVCaptureVideoPreviewLayer.self
    }

    var previewLayer: AVCaptureVideoPreviewLayer {
        layer as! AVCaptureVideoPreviewLayer
    }

    // The source that connects this view's preview layer to the capture session.
    private let source: PreviewSource

    init(source: PreviewSource) {
        self.source = source
        super.init(frame: .zero)
        // The viewfinder's geometry gives this view the full height of the display, which is
        // narrower than the video in photo mode, so the layer crops the sides rather than
        // shrinking the video to fit.
        previewLayer.videoGravity = .resizeAspectFill
#if targetEnvironment(simulator)
        // The capture APIs require running on a real device. If running
        // in Simulator, display a static image to represent the video feed.
        let imageView = UIImageView()
        imageView.image = UIImage(named: "video_mode")
        imageView.contentMode = .scaleAspectFill
        // The image view resizes to fill the preview area.
        imageView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(imageView)
#endif
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setSession(_ session: AVCaptureSession) {
        // Connects the session with the preview layer, which allows the layer
        // to provide a live view of the captured content.
        previewLayer.session = session
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        // Connect once the layer is in a window. A rotation coordinator measures
        // the layer's position in a view hierarchy, which it has only then.
        guard window != nil else { return }
        source.connect(to: self)
    }
}

