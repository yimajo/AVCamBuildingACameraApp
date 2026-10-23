/*
See the LICENSE.txt file for this sample's licensing information.

Abstract:
An object that provides an asynchronous stream capture devices that represent the system-preferred camera.
*/
import AVFoundation

/// An object that provides an asynchronous stream capture devices that represent the system-preferred camera.
nonisolated class SystemPreferredCameraObserver: NSObject {
    
    private let systemPreferredKeyPath = "systemPreferredCamera"
    
    let changes: AsyncStream<AVCaptureDevice?>
    private var continuation: AsyncStream<AVCaptureDevice?>.Continuation?

    override init() {
        let (changes, continuation) = AsyncStream.makeStream(of: AVCaptureDevice?.self)
        self.changes = changes
        self.continuation = continuation
        
        super.init()

        /// Key-value observe the `systemPreferredCamera` class property on `AVCaptureDevice`.
        /// The property is a class property, so there's no key path to observe and this
        /// object adopts the string-based API.
        AVCaptureDevice.self.addObserver(self, forKeyPath: systemPreferredKeyPath, context: nil)
    }

    deinit {
        continuation?.finish()
    }

    override func observeValue(forKeyPath keyPath: String?, of object: Any?, change: [NSKeyValueChangeKey: Any]?, context: UnsafeMutableRawPointer?) {
        switch keyPath {
        case systemPreferredKeyPath:
            // Read the new camera from the class property rather than from the change
            // dictionary. The dictionary types its values as `Any`, so a device this
            // method takes out of it may also be reachable from whatever code changed
            // the property, and passing it along would risk a data race.
            continuation?.yield(AVCaptureDevice.systemPreferredCamera)
        default:
            super.observeValue(forKeyPath: keyPath, of: object, change: change, context: context)
        }
    }
}
