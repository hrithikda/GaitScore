//
//  GaitAnalyzer.swift
//  GaitScore
//
//  The algorithmic core. Turns a window of raw accelerometer samples into
//  step counts, impact and symmetry ratings, and a single 0-100 score.
//

import Foundation

struct GaitAnalyzer {

    // MARK: - Tuning constants

    /// Minimum vector magnitude (in G) for a sample to qualify as a footfall peak.
    /// Includes the ~1G baseline plus movement energy.
    private let peakThresholdG: Double = 1.2

    /// Peaks at or above this magnitude are treated as "high impact".
    private let highImpactG: Double = 2.0

    /// Peaks below this magnitude are treated as "low impact".
    private let lowImpactG: Double = 1.5

    /// Minimum time between two distinct footfalls. Prevents a single physical
    /// step (which produces several adjacent high samples) from counting twice.
    private let minPeakSpacing: TimeInterval = 0.25

    // MARK: - Public API

    /// Analyze a buffer of samples and produce gait metrics.
    func analyzeBuffer(_ data: [SensorDataPoint]) -> GaitMetrics {
        // Need a reasonable amount of data to say anything meaningful.
        guard data.count > 10 else {
            return GaitMetrics(
                currentScore: 0,
                impactRating: .moderate,
                symmetryRating: .fair,
                cadence: 0
            )
        }

        let peaks = detectPeaks(in: data)

        // Fewer than two peaks means we can't measure timing/symmetry.
        guard peaks.count >= 2 else {
            return GaitMetrics(
                currentScore: 0,
                impactRating: .low,
                symmetryRating: .fair,
                cadence: 0
            )
        }

        let (impactRating, impactPenalty) = calculateImpact(from: peaks)
        let (symmetryRating, symmetryPenalty) = calculateSymmetry(from: peaks)
        let cadence = calculateCadence(from: peaks, totalDuration: bufferDuration(data))
        let score = computeScore(impactPenalty: impactPenalty, symmetryPenalty: symmetryPenalty)

        return GaitMetrics(
            currentScore: score,
            impactRating: impactRating,
            symmetryRating: symmetryRating,
            cadence: cadence
        )
    }

    // MARK: - Step detection

    /// A detected footfall: the time it occurred and the peak magnitude.
    private struct Peak {
        let timestamp: TimeInterval
        let magnitude: Double
    }

    /// Local-maximum peak detection over the acceleration magnitude signal.
    ///
    /// A sample is a peak if it is above `peakThresholdG`, is a local maximum
    /// relative to its neighbors, and is at least `minPeakSpacing` seconds after
    /// the previously accepted peak.
    private func detectPeaks(in data: [SensorDataPoint]) -> [Peak] {
        let magnitudes = data.map { $0.magnitude }
        var peaks: [Peak] = []
        var lastPeakTime: TimeInterval = -Double.greatestFiniteMagnitude

        // Skip the first and last sample so we always have both neighbors.
        for i in 1..<(data.count - 1) {
            let current = magnitudes[i]
            let previous = magnitudes[i - 1]
            let next = magnitudes[i + 1]

            let isLocalMax = current >= previous && current > next
            let crossesThreshold = current > peakThresholdG
            let spacedEnough = (data[i].timestamp - lastPeakTime) >= minPeakSpacing

            if isLocalMax && crossesThreshold && spacedEnough {
                peaks.append(Peak(timestamp: data[i].timestamp, magnitude: current))
                lastPeakTime = data[i].timestamp
            }
        }

        return peaks
    }

    // MARK: - Impact

    /// Averages the peak amplitudes and maps the result to an impact rating.
    /// Also returns a 0-1 penalty (0 = soft, 1 = very heavy) for scoring.
    private func calculateImpact(from peaks: [Peak]) -> (rating: ImpactRating, penalty: Double) {
        let averageAmplitude = peaks.map { $0.magnitude }.reduce(0, +) / Double(peaks.count)

        let rating: ImpactRating
        if averageAmplitude >= highImpactG {
            rating = .high
        } else if averageAmplitude <= lowImpactG {
            rating = .low
        } else {
            rating = .moderate
        }

        // Normalize amplitude between the low and high thresholds into 0...1.
        let span = highImpactG - lowImpactG
        let penalty = ((averageAmplitude - lowImpactG) / span).clamped(to: 0...1)

        return (rating, penalty)
    }

    // MARK: - Symmetry

    /// Compares the rhythm of "left" vs "right" footfalls.
    ///
    /// Consecutive peak intervals alternate between legs, so even-indexed
    /// intervals approximate one leg's cadence and odd-indexed intervals the
    /// other. A large gap between the two averages indicates a limp.
    private func calculateSymmetry(from peaks: [Peak]) -> (rating: SymmetryRating, penalty: Double) {
        var intervals: [TimeInterval] = []
        for i in 1..<peaks.count {
            intervals.append(peaks[i].timestamp - peaks[i - 1].timestamp)
        }

        guard intervals.count >= 2 else {
            return (.fair, 0.5)
        }

        var evenIntervals: [TimeInterval] = []  // Right foot
        var oddIntervals: [TimeInterval] = []   // Left foot
        for (index, interval) in intervals.enumerated() {
            if index % 2 == 0 {
                evenIntervals.append(interval)
            } else {
                oddIntervals.append(interval)
            }
        }

        guard !evenIntervals.isEmpty, !oddIntervals.isEmpty else {
            return (.fair, 0.5)
        }

        let evenAvg = average(evenIntervals)
        let oddAvg = average(oddIntervals)
        let overallAvg = average(intervals)

        guard overallAvg > 0 else {
            return (.fair, 0.5)
        }

        // Asymmetry as a fraction of the average stride time. 0 = identical legs.
        let asymmetry = abs(evenAvg - oddAvg) / overallAvg

        let rating: SymmetryRating
        if asymmetry < 0.10 {
            rating = .excellent
        } else if asymmetry < 0.25 {
            rating = .fair
        } else {
            rating = .poor
        }

        // Map asymmetry (cap at 0.5 = 50% difference) onto a 0...1 penalty.
        let penalty = (asymmetry / 0.5).clamped(to: 0...1)

        return (rating, penalty)
    }

    // MARK: - Cadence

    /// Steps per minute over the analyzed window.
    private func calculateCadence(from peaks: [Peak], totalDuration: TimeInterval) -> Int {
        guard totalDuration > 0 else { return 0 }
        let stepsPerSecond = Double(peaks.count) / totalDuration
        return Int((stepsPerSecond * 60).rounded())
    }

    // MARK: - Scoring engine

    /// Blends impact and symmetry penalties into a 0-100 score where 100 is
    /// perfectly symmetrical, soft steps and 0 is heavily asymmetrical, hard steps.
    private func computeScore(impactPenalty: Double, symmetryPenalty: Double) -> Int {
        // Symmetry is weighted slightly higher: a limp is a stronger signal of
        // poor gait quality than heavy-but-even footfalls.
        let impactWeight = 0.45
        let symmetryWeight = 0.55

        let totalPenalty = (impactPenalty * impactWeight) + (symmetryPenalty * symmetryWeight)
        let score = (1.0 - totalPenalty) * 100.0
        return Int(score.rounded()).clamped(to: 0...100)
    }

    // MARK: - Helpers

    private func bufferDuration(_ data: [SensorDataPoint]) -> TimeInterval {
        guard let first = data.first?.timestamp, let last = data.last?.timestamp else { return 0 }
        return max(0, last - first)
    }

    private func average(_ values: [TimeInterval]) -> TimeInterval {
        guard !values.isEmpty else { return 0 }
        return values.reduce(0, +) / Double(values.count)
    }
}

// MARK: - Comparable clamping

extension Comparable {
    /// Constrains a value to the given closed range.
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
