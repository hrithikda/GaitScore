//
//  Models.swift
//  GaitScore
//
//  Core data models used across the gait-analysis pipeline.
//

import Foundation

/// Qualitative rating for how forceful the user's footfalls are.
/// Lower impact (softer steps) is healthier for joints.
enum ImpactRating: String, CaseIterable, Identifiable {
    case low = "Low"
    case moderate = "Moderate"
    case high = "High"

    var id: String { rawValue }

    /// SF Symbol that visually represents the rating.
    var symbolName: String {
        switch self {
        case .low: return "feather"
        case .moderate: return "figure.walk"
        case .high: return "bolt.fill"
        }
    }

    /// Short, human-friendly description shown on the dashboard.
    var detail: String {
        switch self {
        case .low: return "Soft, controlled steps"
        case .moderate: return "Average footfall force"
        case .high: return "Heavy, jarring steps"
        }
    }
}

/// Qualitative rating for left/right timing balance.
/// Excellent means both legs move with near-identical rhythm.
enum SymmetryRating: String, CaseIterable, Identifiable {
    case excellent = "Excellent"
    case fair = "Fair"
    case poor = "Poor"

    var id: String { rawValue }

    var symbolName: String {
        switch self {
        case .excellent: return "checkmark.seal.fill"
        case .fair: return "equal.circle"
        case .poor: return "exclamationmark.triangle.fill"
        }
    }

    var detail: String {
        switch self {
        case .excellent: return "Balanced left & right"
        case .fair: return "Minor timing drift"
        case .poor: return "Favoring one leg"
        }
    }
}

/// The aggregated result of analyzing one buffer of motion data.
struct GaitMetrics: Equatable {
    /// Overall walk-quality score, 0 (poor) to 100 (excellent).
    var currentScore: Int
    var impactRating: ImpactRating
    var symmetryRating: SymmetryRating

    /// Average steps-per-minute detected in the analyzed window.
    var cadence: Int

    /// A neutral default used before any real data has been processed.
    static let placeholder = GaitMetrics(
        currentScore: 0,
        impactRating: .moderate,
        symmetryRating: .fair,
        cadence: 0
    )
}

/// A single accelerometer reading captured from device motion.
struct SensorDataPoint: Identifiable {
    let id = UUID()

    /// Seconds since reference; used to compute step timing intervals.
    let timestamp: TimeInterval

    /// User acceleration components in G (gravity already removed).
    let x: Double
    let y: Double
    let z: Double

    /// Euclidean magnitude of the 3D acceleration vector in G.
    var magnitude: Double {
        (x * x + y * y + z * z).squareRoot()
    }
}
