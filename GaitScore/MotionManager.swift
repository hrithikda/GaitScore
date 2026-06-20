//
//  MotionManager.swift
//  GaitScore
//
//  Wraps CoreMotion. Streams device-motion at 50Hz, keeps a rolling 3-second
//  buffer of user acceleration, and emits a snapshot every 2 seconds.
//

import Foundation
import CoreMotion

final class MotionManager: ObservableObject {

    // MARK: - Configuration

    /// Sampling rate for device motion updates.
    private let sampleRate: Double = 50.0

    /// Maximum age of samples kept in the rolling buffer.
    private let bufferWindow: TimeInterval = 3.0

    /// How often a buffer snapshot is handed off for analysis.
    private let analysisInterval: TimeInterval = 2.0

    // MARK: - CoreMotion

    private let motionManager = CMMotionManager()
    private let motionQueue = OperationQueue()
    private var analysisTimer: Timer?

    // MARK: - State

    /// Rolling buffer of recent samples. Access is serialized via `bufferLock`.
    private var buffer: [SensorDataPoint] = []
    private let bufferLock = NSLock()

    /// Reference start time so timestamps begin near zero.
    private var startTime: TimeInterval = 0

    @Published private(set) var isAvailable: Bool

    /// Called on the main thread every `analysisInterval` with the latest window.
    var onBufferReady: (([SensorDataPoint]) -> Void)?

    // MARK: - Init

    init() {
        isAvailable = CMMotionManager().isDeviceMotionAvailable
        motionQueue.name = "com.gaitscore.motion"
        motionQueue.maxConcurrentOperationCount = 1
    }

    // MARK: - Tracking control

    /// Begins streaming device motion at 50Hz and schedules periodic analysis.
    func startTracking() {
        guard motionManager.isDeviceMotionAvailable else {
            isAvailable = false
            return
        }
        guard !motionManager.isDeviceMotionActive else { return }

        clearBuffer()
        startTime = Date().timeIntervalSinceReferenceDate

        motionManager.deviceMotionUpdateInterval = 1.0 / sampleRate
        motionManager.startDeviceMotionUpdates(to: motionQueue) { [weak self] motion, _ in
            guard let self, let motion else { return }
            self.ingest(motion)
        }

        // Timer must be scheduled on the main run loop to fire reliably.
        let timer = Timer(timeInterval: analysisInterval, repeats: true) { [weak self] _ in
            self?.flushBufferForAnalysis()
        }
        RunLoop.main.add(timer, forMode: .common)
        analysisTimer = timer
    }

    /// Stops motion updates and cancels the analysis timer.
    func stopTracking() {
        if motionManager.isDeviceMotionActive {
            motionManager.stopDeviceMotionUpdates()
        }
        analysisTimer?.invalidate()
        analysisTimer = nil
        clearBuffer()
    }

    // MARK: - Data ingestion

    /// Converts a CoreMotion sample into a `SensorDataPoint` and stores it,
    /// trimming anything older than the buffer window.
    private func ingest(_ motion: CMDeviceMotion) {
        // userAcceleration already has gravity removed by CoreMotion.
        let timestamp = Date().timeIntervalSinceReferenceDate - startTime
        let point = SensorDataPoint(
            timestamp: timestamp,
            x: motion.userAcceleration.x,
            y: motion.userAcceleration.y,
            z: motion.userAcceleration.z
        )

        bufferLock.lock()
        buffer.append(point)
        // Drop samples older than `bufferWindow` seconds (rolling window).
        let cutoff = timestamp - bufferWindow
        while let first = buffer.first, first.timestamp < cutoff {
            buffer.removeFirst()
        }
        bufferLock.unlock()
    }

    /// Snapshots the current buffer, delivers it on the main thread, then clears it.
    private func flushBufferForAnalysis() {
        bufferLock.lock()
        let snapshot = buffer
        buffer.removeAll(keepingCapacity: true)
        bufferLock.unlock()

        guard !snapshot.isEmpty else { return }
        DispatchQueue.main.async { [weak self] in
            self?.onBufferReady?(snapshot)
        }
    }

    private func clearBuffer() {
        bufferLock.lock()
        buffer.removeAll(keepingCapacity: true)
        bufferLock.unlock()
    }

    deinit {
        stopTracking()
    }
}
