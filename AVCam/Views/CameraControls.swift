/*
See the LICENSE.txt file for this sample's licensing information.

Abstract:
A view that presents the camera's controls.
*/

import SwiftUI
import AVFoundation

/// A view that presents the camera's controls.
struct CameraControls<CameraModel: Camera>: View {

    @State var camera: CameraModel
    @Binding var swipeDirection: SwipeDirection

    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    // The distance the badge sits below the top of the controls.
    private let badgeInset = CGFloat(20)

    private var isRegularSize: Bool {
        horizontalSizeClass == .regular && verticalSizeClass == .regular
    }

    var body: some View {
        Group {
            if isRegularSize {
                RegularCameraControls(camera: camera, swipeDirection: $swipeDirection)
            } else {
                CompactCameraControls(camera: camera, swipeDirection: $swipeDirection)
            }
        }
        .overlay(alignment: .top) {
            Group {
                switch camera.captureMode {
                case .photo:
                    LiveBadge()
                        .opacity(camera.captureActivity.isLivePhoto ? 1.0 : 0.0)
                case .video:
                    RecordingTimeView(time: camera.captureActivity.currentTime)
                }
            }
            .padding(.top, badgeInset)
        }
        .overlay {
            StatusOverlayView(status: camera.status)
        }
    }
}

/// A view that arranges the camera's controls vertically.
///
/// The two rows below the video match the Camera app's arrangement: the capture button on its
/// own, and the controls a person reaches for between captures along the bottom.
private struct CompactCameraControls<CameraModel: Camera>: View {

    @State var camera: CameraModel
    @Binding var swipeDirection: SwipeDirection

    // The gap between the capture button and the row below it.
    private let captureButtonSpacing = CGFloat(12)

    var body: some View {
        VStack(spacing: 0) {
            FeaturesToolbar(camera: camera)
                // Sit below the top of the safe area rather than against it.
                .padding(.top, 20)
            Spacer()
            CaptureButton(camera: camera)
                .padding(.bottom, captureButtonSpacing)
            BottomToolbar(camera: camera, swipeDirection: $swipeDirection)
                .padding(.bottom)
        }
    }
}

/// A view that presents the photo well, the capture mode picker, and the camera selection.
private struct BottomToolbar<CameraModel: Camera>: View {

    @State var camera: CameraModel
    @Binding var swipeDirection: SwipeDirection

    var body: some View {
        HStack {
            ThumbnailButton(camera: camera)
                // Hide the thumbnail button when a person interacts with capture controls.
                .opacity(camera.prefersMinimizedUI ? 0 : 1)
                // Hide it until the capture session runs, using a custom modifier.
                .hidden(until: camera.status == .running)
            Spacer()
            CaptureModeView(camera: camera, direction: $swipeDirection)
            Spacer()
            SwitchCameraButton(camera: camera)
                // Hide the camera selection when a person interacts with capture controls.
                .opacity(camera.prefersMinimizedUI ? 0 : 1)
                // Hide it until the capture session runs, using a custom modifier.
                .hidden(until: camera.status == .running)
        }
        .foregroundColor(.white)
        .font(.system(size: 24))
        .padding([.leading, .trailing])
    }
}

/// A view that arranges the camera's controls in a horizontal bar.
private struct RegularCameraControls<CameraModel: Camera>: View {

    @State var camera: CameraModel
    @Binding var swipeDirection: SwipeDirection

    // The widest the row of controls grows, which keeps them together on a wide display.
    private let maxControlsWidth = CGFloat(600)

    var body: some View {
        VStack {
            Spacer()
            HStack(spacing: 0) {
                // The toolbar takes the width its buttons need, and the zones on either side share
                // the rest equally, which keeps the capture button centered.
                CaptureModeView(camera: camera, direction: $swipeDirection)
                    .frame(maxWidth: .infinity)
                MainToolbar(camera: camera)
                FeaturesToolbar(camera: camera)
                    .frame(maxWidth: .infinity)
            }
            .frame(maxWidth: maxControlsWidth)
            .padding(.horizontal)
            .padding(.bottom, 32)
        }
    }
}

#Preview {
    CameraControls(camera: PreviewCameraModel(), swipeDirection: .constant(.left))
}
