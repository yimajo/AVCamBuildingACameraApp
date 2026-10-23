/*
See the LICENSE.txt file for this sample's licensing information.

Abstract:
The geometry of the viewfinder.
*/

import CoreGraphics

/// The geometry of the viewfinder.
///
/// The preview and the camera UI both lay out against the rectangles this type computes.
struct ViewfinderGeometry {

    /// The portrait-orientation aspect ratio of the viewfinder in photo capture mode.
    private static let photoAspectRatio = 3.0 / 4.0

    /// The portrait-orientation aspect ratio of the viewfinder in video capture mode.
    private static let movieAspectRatio = 9.0 / 16.0

    /// The share of the unused height above the video, which leaves the larger band below it for
    /// the controls.
    ///
    /// Measured from the Camera app: 37.9% in photo mode and 38.5% in video mode.
    private static let topBandShare = 0.38

    /// The display's width-to-height ratio at which the video takes the full height.
    ///
    /// Measured rather than derived. A display this wide is close to the video's shape, so
    /// insetting it leaves a band of unused space instead of margins for the controls.
    private static let fullHeightAspectRatio = 0.6

    /// Returns the rectangle the video occupies within the specified bounds.
    ///
    /// A regular interface fills the bounds. A compact interface insets the video to the capture
    /// mode's aspect ratio, except on a display near the video's shape, where the video takes the
    /// full height and centers horizontally.
    static func rect(for captureMode: CaptureMode, in bounds: CGRect, isCompact: Bool) -> CGRect {
        guard isCompact else { return bounds }
        let aspectRatio = aspectRatio(for: captureMode)

        guard bounds.width / bounds.height < fullHeightAspectRatio else {
            // The bounds cap the width, so a frame wider than the display crops rather than shrinks.
            let width = min(bounds.width, bounds.height * aspectRatio)
            // Half of the unused width, which centers the video horizontally.
            let leadingInset = (bounds.width - width) / 2
            return CGRect(x: bounds.minX + leadingInset,
                          y: bounds.minY,
                          width: width,
                          height: bounds.height)
        }

        let height = bounds.width / aspectRatio
        guard height <= bounds.height else { return bounds }
        // The smaller share of the unused height, which raises the video above center.
        let topInset = (bounds.height - height) * topBandShare
        return CGRect(x: bounds.minX,
                      y: bounds.minY + topInset,
                      width: bounds.width,
                      height: height)
    }

    /// The ratio of the viewfinder's width to its height in a capture mode.
    private static func aspectRatio(for captureMode: CaptureMode) -> CGFloat {
        switch captureMode {
        case .photo: photoAspectRatio
        case .video: movieAspectRatio
        }
    }
}
