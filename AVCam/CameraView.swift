/*
See the LICENSE.txt file for this sample's licensing information.

Abstract:
The main user interface for the sample app.
*/

import SwiftUI
import AVFoundation
import AVKit

struct CameraView<CameraModel: Camera>: View {

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State var camera: CameraModel

    // The direction a person swipes on the camera preview or mode selector.
    @State var swipeDirection = SwipeDirection.left

    // The size of the area the preview draws in, which the viewfinder places the video inside.
    @State private var previewSize = CGSize.zero

    private var isRegularSize: Bool {
        horizontalSizeClass == .regular && verticalSizeClass == .regular
    }

    // Anything short of a fully regular canvas insets the video, so this negates `isRegularSize`
    // rather than testing for a compact size class, which a `nil` size class doesn't match.
    private var isCompact: Bool { !isRegularSize }

    var body: some View {
        ZStack {
            // A view that provides a preview of the captured content. It presents a transition
            // effect on reconfiguration changes.
            CameraPreview(source: camera.previewSource,
                          captureMode: camera.captureMode,
                          isSwitchingModes: camera.isSwitchingModes,
                          isSwitchingVideoDevices: camera.isSwitchingVideoDevices,
                          isBackgrounded: scenePhase == .background,
                          isCompact: isCompact)
                // Handle capture events from device hardware buttons.
                .onCameraCaptureEvent(defaultSoundDisabled: true) { event in
                    if event.phase == .ended {
                        let sound: AVCaptureEventSound
                        switch camera.captureMode {
                        case .photo:
                            sound = .cameraShutter
                            // Capture a photo when pressing a hardware button.
                            await camera.capturePhoto()
                        case .video:
                            sound = camera.captureActivity.isRecording ?
                                .endVideoRecording : .beginVideoRecording
                            // Toggle video recording when pressing a hardware button.
                            await camera.toggleRecording()
                        }
                        // Play a sound when capturing by clicking an AirPods stem.
                        if event.shouldPlaySound {
                            event.play(sound)
                        }
                    }
                }
                // Measure the area the preview draws in.
                .onGeometryChange(for: CGSize.self) { $0.size } action: { previewSize = $0 }
                // Focus and expose at the tapped point.
                .onTapGesture { location in
                    // The capture service converts the point through the preview layer, so it
                    // has to arrive in the video's coordinate space.
                    let video = ViewfinderGeometry.rect(for: camera.captureMode,
                                                        in: CGRect(origin: .zero,
                                                                   size: previewSize),
                                                        isCompact: isCompact)
                    guard video.contains(location) else { return }
                    let point = CGPoint(x: location.x - video.minX,
                                        y: location.y - video.minY)
                    Task { await camera.focusAndExpose(at: point) }
                }
                // Switch between capture modes by swiping left and right.
                .simultaneousGesture(swipeGesture)
                /// The value of `shouldFlashScreen` changes briefly to `true` when capture
                /// starts, and then immediately changes to `false`. Use this change to
                /// flash the screen to provide visual feedback when capturing photos.
                .opacity(camera.shouldFlashScreen ? 0 : 1)
                // The video covers the whole display. Honoring the insets would leave it only
                // the space the system bars don't take.
                .ignoresSafeArea()
            // The camera's controls. They lay out against the same area the viewfinder does, so a
            // control can't come to rest where the video isn't. They stay inside the safe area
            // apart from the side the vertical toolbar takes, where insetting would push them
            // off center.
            CameraControls(camera: camera, swipeDirection: $swipeDirection)
                .ignoresSafeAreaAtToolbarEdge()
        }
    }

    var swipeGesture: some Gesture {
        DragGesture(minimumDistance: 50)
            .onEnded {
                // Capture swipe direction.
                swipeDirection = $0.translation.width < 0 ? .left : .right
            }
    }
}

#Preview {
    CameraView(camera: PreviewCameraModel())
}

/// A modifier that extends a view across the side where the system places the vertical toolbar.
@available(iOS 27.1, *)
private struct ToolbarEdgeSafeArea: ViewModifier {

    // The side where the system places the vertical toolbar, and `nil` where it places none.
    @Environment(\.toolbarVerticalEdge) private var toolbarEdge

    private var edges: Edge.Set {
        switch toolbarEdge {
        case .leading: .leading
        case .trailing: .trailing
        default: []
        }
    }

    func body(content: Content) -> some View {
        content.ignoresSafeArea(edges: edges)
    }
}

private extension View {

    /// Extends this view across the side the vertical toolbar occupies.
    ///
    /// The environment value that reports the side is new in iOS 27.1. Earlier releases keep the
    /// view inside the safe area.
    @ViewBuilder
    func ignoresSafeAreaAtToolbarEdge() -> some View {
        if #available(iOS 27.1, *) {
            modifier(ToolbarEdgeSafeArea())
        } else {
            self
        }
    }
}

enum SwipeDirection {
    case left
    case right
}
