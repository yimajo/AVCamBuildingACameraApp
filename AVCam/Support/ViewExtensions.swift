/*
See the LICENSE.txt file for this sample's licensing information.

Abstract:
Extensions and supporting SwiftUI types.
*/

import SwiftUI
import UIKit

/// The dimensions the app's round controls share.
extension CGFloat {
    /// The diameter of the capture button, the largest control in the toolbar.
    static let captureDiameter: CGFloat = 68
    /// The diameter of the toolbar's other round controls, which sit below the capture
    /// button in the visual hierarchy.
    static let buttonDiameter: CGFloat = 48
    /// The width of the glass bezel around the capture button and the photo well.
    static let bezelWidth: CGFloat = 5
}

/// A button style for the camera's symbol buttons, which draws them on the background you choose.
struct CameraButtonStyle: ButtonStyle {
    
    @Environment(\.isEnabled) private var isEnabled: Bool
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    /// The point size of the symbol a button draws.
    ///
    /// Measured from the Camera app, whose top-row symbols stand 20 pt tall and whose round
    /// buttons hold a symbol 22 pt tall inside a 48 pt circle.
    enum Size: CGFloat {
        case small = 20
        case large = 22
    }

    /// What a button draws behind its symbol.
    enum Background {
        /// Dark glass, which the capture controls use.
        case glass
        /// A thin material, which the photo well and the camera selection use.
        case material
        /// Nothing, which leaves the symbol over the video.
        case plain
    }
    
    private let size: Size
    private let background: Background
    
    init(size: Size, background: Background = .glass) {
        self.size = size
        self.background = background
    }
    
    @ViewBuilder
    func makeBody(configuration: Configuration) -> some View {
        let label = configuration.label
            .foregroundColor(isEnabled ? .primary : Color(white: 0.4))
            .font(.system(size: size.rawValue))
            // Pad buttons on devices that use the `regular` size class,
            // and also when explicitly requesting large buttons.
            .padding(isRegularSize || size == .large ? 10.0 : 8.0)
            // Large buttons take a fixed diameter so every round control matches.
            .frame(width: diameter, height: diameter)
        switch background {
        case .glass: label.darkGlass(in: shape)
        case .material: label.thinMaterial(in: shape)
        case .plain: label
        }
    }
    
    private var diameter: CGFloat? {
        size == .large ? .buttonDiameter : nil
    }
    
    private var shape: AnyShape {
        size == .small ? AnyShape(.capsule) : AnyShape(.circle)
    }
    
    private var isRegularSize: Bool {
        horizontalSizeClass == .regular && verticalSizeClass == .regular
    }
}

extension View {
    /// Applies clear Liquid Glass over a dimming layer, in the shape you specify.
    ///
    /// The clear variant doesn't adapt, so the dimming keeps a control legible over a
    /// bright scene.
    func darkGlass(in shape: some Shape = .capsule) -> some View {
        glassEffect(.clear.interactive(), in: shape)
            .background(.black.opacity(0.35), in: shape)
    }
    
    /// Applies a thin material behind this view, in the shape you specify.
    func thinMaterial(in shape: some Shape = .circle) -> some View {
        background(.thinMaterial, in: shape)
    }
    
    /// Hides this view until the capture session is running.
    ///
    /// This keeps the preview the first thing to appear at launch.
    func hidden(until isRunning: Bool) -> some View {
        opacity(isRunning ? 1 : 0)
            .animation(.easeIn(duration: 0.3), value: isRunning)
    }
}

// The Photos picker builds its label in a `@Sendable` closure, so this initializer
// stays available outside the main actor.
nonisolated extension Image {
    init(_ image: CGImage) {
        self.init(uiImage: UIImage(cgImage: image))
    }
}
