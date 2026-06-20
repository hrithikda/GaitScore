//
//  DashboardViewModel.swift
//  GaitScore
//
//  Bridges the MotionManager and GaitAnalyzer to the SwiftUI dashboard.
//

import Foundation
import Combine

@MainActor
final class DashboardViewModel: ObservableObject {

    // MARK: - Published UI state

    @Published private(set) var isTracking: Bool = false
    @Published private(set) var currentScore: Int = 0
    @Published private(set) var impactText: String = "—"
    @Published private(set) var symmetryText: String = "—"
    @Published private(set) var impactDetail: String = "Awaiting data"
    @Published private(set) var symmetryDetail: String = "Awaiting data"
    @Published private(set) var impactSymbol: String = "figure.walk"
    @Published private(set) var symmetrySymbol: String = "equal.circle"
    @Published private(set) var cadence: Int = 0
    @Published private(set) var statusMessage: String = "Tap start, then place your phone in a pocket and walk."

    // MARK: - Dependencies

    private let motionManager: MotionManager
    private let analyzer: GaitAnalyzer

    // MARK: - Init

    init(motionManager: MotionManager = MotionManager(),
         analyzer: GaitAnalyzer = GaitAnalyzer()) {
        self.motionManager = motionManager
        self.analyzer = analyzer

        // Route each ready buffer through the analyzer and update the UI.
        self.motionManager.onBufferReady = { [weak self] buffer in
            self?.process(buffer: buffer)
        }
    }

    // MARK: - User actions

    /// Toggles tracking on/off from the dashboard button.
    func toggleTracking() {
        isTracking ? stop() : start()
    }

    private func start() {
        guard motionManager.isAvailable else {
            statusMessage = "Motion sensors are unavailable on this device."
            return
        }
        motionManager.startTracking()
        isTracking = true
        statusMessage = "Analyzing your gait… keep walking."
    }

    private func stop() {
        motionManager.stopTracking()
        isTracking = false
        statusMessage = "Analysis stopped. Tap start to measure again."
    }

    // MARK: - Pipeline

    /// Runs analysis off the published path and applies results to the UI.
    private func process(buffer: [SensorDataPoint]) {
        let metrics = analyzer.analyzeBuffer(buffer)
        apply(metrics)
    }

    private func apply(_ metrics: GaitMetrics) {
        currentScore = metrics.currentScore
        cadence = metrics.cadence

        impactText = metrics.impactRating.rawValue
        impactDetail = metrics.impactRating.detail
        impactSymbol = metrics.impactRating.symbolName

        symmetryText = metrics.symmetryRating.rawValue
        symmetryDetail = metrics.symmetryRating.detail
        symmetrySymbol = metrics.symmetryRating.symbolName

        if metrics.cadence == 0 {
            statusMessage = "No steps detected yet — start walking."
        } else {
            statusMessage = "Live · \(metrics.cadence) steps/min"
        }
    }
}
