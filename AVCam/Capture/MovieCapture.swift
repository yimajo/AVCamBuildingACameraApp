/*
See the LICENSE.txt file for this sample's licensing information.

Abstract:
An object that manages a movie capture output to record videos.
*/

import AVFoundation

enum MovieCaptureError: Error {
    case noRecordingInProgress
    case noMovieRecorded
}

/// An object that manages a movie capture output to record videos.
nonisolated final class MovieCapture: OutputService {

    /// A value that indicates the current state of movie capture.
    private(set) var captureActivity: CaptureActivity = .idle {
        didSet { activityContinuation.yield(captureActivity) }
    }

    /// An asynchronous sequence of this service's capture activity.
    let captureActivities: AsyncStream<CaptureActivity>
    private let activityContinuation: AsyncStream<CaptureActivity>.Continuation

    init() {
        // Retain only the most recent activity.
        let (activities, continuation) = AsyncStream<CaptureActivity>.makeStream(
            bufferingPolicy: .bufferingNewest(1))
        captureActivities = activities
        activityContinuation = continuation
    }

    deinit {
        activityContinuation.finish()
    }

    /// The capture output type for this service.
    let output = AVCaptureMovieFileOutput()
    // An internal alias for the output.
    private var movieOutput: AVCaptureMovieFileOutput { output }

    /// A Boolean value that indicates whether the output is recording a movie.
    ///
    /// This is the output's own state, which makes it the authoritative answer to
    /// whether a recording is in progress. `captureActivity` reaches observers
    /// asynchronously, so it can lag behind this value.
    var isRecording: Bool { movieOutput.isRecording }

    // A delegate object to respond to movie capture events.
    private var delegate: MovieCaptureDelegate?
    
    // The interval at which to update the recording time.
    private let refreshInterval = Duration.milliseconds(250)
    private var durationTask: Task<Void, Never>?
    
    // A Boolean value that indicates whether the currently selected camera's
    // active format supports HDR.
    private var isHDRSupported = false

    // MARK: - Capturing a movie

    /// Starts movie recording.
    func startRecording() {
        // Return early if already recording.
        guard !movieOutput.isRecording else { return }

        // Start a timer to update the recording time.
        startMonitoringDuration()

        let delegate = MovieCaptureDelegate()
        self.delegate = delegate
        movieOutput.startRecording(to: URL.movieFileURL, recordingDelegate: delegate)
    }
    
    /// Stops movie recording.
    /// - Returns: A `Movie` object that represents the captured movie.
    func stopRecording() async throws -> Movie {
        guard let delegate else { throw MovieCaptureError.noRecordingInProgress }
        // Release the delegate now. The output calls it exactly once per recording
        // request, so this object has no further use for it either way.
        self.delegate = nil

        /// Stops recording, which causes the output to call the `MovieCaptureDelegate` object.
        movieOutput.stopRecording()
        stopMonitoringDuration()

        // The delegate may have already reported its outcome, because recording also
        // ends on its own when an error occurs or when something reconfigures the
        // session. Its sequence buffers that outcome, so awaiting it here works no
        // matter which happened first.
        guard let movie = try await delegate.movies.first(where: { _ in true }) else {
            throw MovieCaptureError.noMovieRecorded
        }
        return movie
    }

    // MARK: - Movie capture delegate
    /// A delegate object that responds to the capture output finalizing movie recording.
    private nonisolated class MovieCaptureDelegate: NSObject, AVCaptureFileOutputRecordingDelegate {

        /// A sequence that produces the recorded movie, or throws the error that ended recording.
        ///
        /// The output calls this object exactly once for each recording request, and that
        /// call can arrive before anything awaits the result. Buffering the outcome in a
        /// stream keeps it available for whenever the caller asks.
        let movies: AsyncThrowingStream<Movie, Error>
        private let continuation: AsyncThrowingStream<Movie, Error>.Continuation

        override init() {
            let (movies, continuation) = AsyncThrowingStream.makeStream(of: Movie.self)
            self.movies = movies
            self.continuation = continuation
            super.init()
        }

        func fileOutput(_ output: AVCaptureFileOutput, didFinishRecordingTo outputFileURL: URL, from connections: [AVCaptureConnection], error: Error?) {
            if let error {
                // If an error occurs, throw it to the caller.
                continuation.finish(throwing: error)
            } else {
                // Provide a new movie object.
                continuation.yield(Movie(url: outputFileURL))
                continuation.finish()
            }
        }
    }
    
    // MARK: - Monitoring recorded duration
    
    // Starts polling the output for the duration it has recorded.
    //
    // The movie output reports its recorded duration but doesn't call back as it
    // changes, so sampling it is the only way to drive the elapsed-time display.
    // The `isolation` parameter hands the task the caller's actor, which keeps these
    // writes in the same domain as the rest of this object's state.
    private func startMonitoringDuration(isolation: isolated (any Actor)? = #isolation) {
        captureActivity = .movieCapture()
        durationTask = Task {
            _ = isolation
            while !Task.isCancelled {
                try? await Task.sleep(for: refreshInterval)
                // Check for cancellation again before publishing. The sleep above
                // swallows the cancellation error, and cancellation can also land
                // after a sleep completes normally, so without this check the loop
                // publishes one more duration after `stopMonitoringDuration()` has
                // already published `.idle` — which leaves the UI stuck in its
                // recording state.
                guard !Task.isCancelled else { break }
                // Read the duration from the output rather than counting ticks, so
                // the displayed time doesn't drift with the polling interval.
                captureActivity = .movieCapture(duration: movieOutput.recordedDuration.seconds)
            }
        }
    }

    /// Stops the timer and resets the time to `CMTime.zero`.
    private func stopMonitoringDuration() {
        durationTask?.cancel()
        durationTask = nil
        captureActivity = .idle
    }
    
    func updateConfiguration(for device: AVCaptureDevice) {
        // The app supports HDR video capture if the active format supports it.
        isHDRSupported = device.activeFormat10BitVariant != nil

        // The output has a video connection only while the session contains it, which is the
        // case in video capture mode. Adding the output creates a new connection, so the service
        // configures it here rather than when recording starts.
        guard let connection = movieOutput.connection(with: .video) else { return }

        // Configure the connection for HEVC capture.
        if movieOutput.availableVideoCodecTypes.contains(.hevc) {
            movieOutput.setOutputSettings([AVVideoCodecKey: AVVideoCodecType.hevc], for: connection)
        }

        // Stabilize the video this output records. Stabilization crops the video to leave room to
        // correct for camera motion, so configuring it here, rather than when recording starts,
        // avoids changing the framing at the moment recording begins. Passing `auto` lets the
        // system choose a mode that suits the active format and frame rate.
        if connection.isVideoStabilizationSupported {
            connection.preferredVideoStabilizationMode = .auto
        }
    }

    // MARK: - Configuration
    /// Returns the capabilities for this capture service.
    var capabilities: CaptureCapabilities {
        CaptureCapabilities(isHDRSupported: isHDRSupported)
    }
}
