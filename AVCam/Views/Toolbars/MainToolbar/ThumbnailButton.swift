/*
See the LICENSE.txt file for this sample's licensing information.

Abstract:
A view that displays a thumbnail of the last captured media.
*/

import SwiftUI
import PhotosUI

/// A view that displays a thumbnail of the last captured media.
///
/// Tapping the view opens the Photos picker.
struct ThumbnailButton<CameraModel: Camera>: View {
    
	@State var camera: CameraModel
    
    @State private var selectedItems: [PhotosPickerItem] = []
	
    var body: some View {
        // Read the thumbnail before building the picker. Its label closure is
        // `@Sendable`, so the closure can't reach the camera's main actor-isolated
        // state itself.
        let thumbnail = camera.thumbnail
        // Match both media types the app captures. Filtering to images alone hides
        // recorded movies, even though the app saves them to the library.
        PhotosPicker(selection: $selectedItems, matching: .any(of: [.images, .videos]), photoLibrary: .shared()) {
            thumbnailImage(thumbnail)
        }
		.frame(width: .buttonDiameter, height: .buttonDiameter)
		.clipShape(.circle)
		.thinMaterial(in: .circle)
        .disabled(camera.captureActivity.isRecording)
    }

    // Builds the picker's label. The label closure above is `@Sendable`, so this
    // method is `nonisolated` for that closure to call it.
    @ViewBuilder
    nonisolated private func thumbnailImage(_ thumbnail: CGImage?) -> some View {
        if let thumbnail {
            Image(thumbnail)
                .resizable()
                .scaledToFill()
                .animation(.easeInOut(duration: 0.3), value: thumbnail)
        } else {
            // The placeholder scales to the well rather than inheriting the toolbar's font size,
            // inset so the glyph doesn't reach the bezel.
            Image(systemName: "photo")
                .resizable()
                .scaledToFit()
                .padding(10)
        }
    }
}
