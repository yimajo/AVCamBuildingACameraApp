/*
See the LICENSE.txt file for this sample's licensing information.

Abstract:
A Locked Camera Capture extension for AVCam.
*/

import ExtensionKit
import Foundation
import LockedCameraCapture
import SwiftUI
import os

// This type is main-actor isolated, by the app's default actor isolation, but
// `LockedCameraCaptureExtension` isn't, so the conformance carries the isolation.
@main
struct AVCamCaptureExtension: @MainActor LockedCameraCaptureExtension {
    
    @State private var camera = CameraModel()
    
    var body: some LockedCameraCaptureExtensionScene {
        LockedCameraCaptureUIScene { session in
            CameraView(camera: camera)
                .statusBarHidden(true)
                .task {
                    // Start the capture pipeline.
                    await camera.start()
                }
        }
    }
}

/// A global logger for the app.
nonisolated let logger = Logger()
