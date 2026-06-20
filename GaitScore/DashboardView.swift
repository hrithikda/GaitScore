//
//  DashboardView.swift
//  GaitScore
//
//  A polished, dark-mode dashboard for live gait analysis.
//

import SwiftUI

struct DashboardView: View {
    @StateObject private var viewModel = DashboardViewModel()

    var body: some View {
        ZStack {
            backgroundGradient

            VStack(spacing: 28) {
                header

                ScoreRing(
                    score: viewModel.currentScore,
                    isTracking: viewModel.isTracking
                )
                .frame(width: 260, height: 260)
                .padding(.top, 8)

                statusBadge

                HStack(spacing: 16) {
                    MetricCard(
                        title: "Impact",
                        value: viewModel.impactText,
                        detail: viewModel.impactDetail,
                        symbol: viewModel.impactSymbol,
                        tint: .orange
                    )
                    MetricCard(
                        title: "Symmetry",
                        value: viewModel.symmetryText,
                        detail: viewModel.symmetryDetail,
                        symbol: viewModel.symmetrySymbol,
                        tint: .cyan
                    )
                }
                .padding(.horizontal)

                Spacer()

                TrackingButton(isTracking: viewModel.isTracking) {
                    viewModel.toggleTracking()
                }
                .padding(.horizontal)
                .padding(.bottom, 12)
            }
            .padding(.top, 16)
        }
    }

    // MARK: - Subviews

    private var backgroundGradient: some View {
        LinearGradient(
            colors: [Color(red: 0.05, green: 0.06, blue: 0.10),
                     Color(red: 0.02, green: 0.02, blue: 0.04)],
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
    }

    private var header: some View {
        VStack(spacing: 4) {
            Text("GaitScore")
                .font(.system(size: 30, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            Text("Walk Quality Analysis")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var statusBadge: some View {
        HStack(spacing: 8) {
            if viewModel.isTracking {
                Circle()
                    .fill(Color.green)
                    .frame(width: 8, height: 8)
            }
            Text(viewModel.statusMessage)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 24)
    }
}

// MARK: - Score ring

/// Circular progress ring that color-codes the current score.
private struct ScoreRing: View {
    let score: Int
    let isTracking: Bool

    private var progress: Double { Double(score) / 100.0 }

    private var ringColor: Color {
        switch score {
        case 80...100: return .green
        case 50..<80: return .yellow
        default: return .red
        }
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.08), lineWidth: 22)

            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    AngularGradient(
                        gradient: Gradient(colors: [ringColor.opacity(0.6), ringColor]),
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: 22, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .shadow(color: ringColor.opacity(0.5), radius: 12)
                .animation(.easeInOut(duration: 0.6), value: progress)

            VStack(spacing: 2) {
                Text("\(score)")
                    .font(.system(size: 72, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .contentTransition(.numericText())
                    .animation(.easeInOut, value: score)
                Text("WALK SCORE")
                    .font(.caption2.weight(.semibold))
                    .tracking(2)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - Metric card

private struct MetricCard: View {
    let title: String
    let value: String
    let detail: String
    let symbol: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: symbol)
                    .font(.title2)
                    .foregroundStyle(tint)
                Spacer()
            }

            Text(title.uppercased())
                .font(.caption2.weight(.semibold))
                .tracking(1.5)
                .foregroundStyle(.secondary)

            Text(value)
                .font(.title3.weight(.bold))
                .foregroundStyle(.white)

            Text(detail)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.white.opacity(0.06))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(tint.opacity(0.25), lineWidth: 1)
                )
        )
    }
}

// MARK: - Tracking button

/// Start/Stop control that pulses while tracking is active.
private struct TrackingButton: View {
    let isTracking: Bool
    let action: () -> Void

    @State private var pulse = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: isTracking ? "stop.fill" : "play.fill")
                Text(isTracking ? "Stop Analysis" : "Start Analysis")
                    .font(.headline)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
            .background(
                Capsule()
                    .fill(isTracking ? Color.red : Color.accentColor)
            )
            .overlay(
                Capsule()
                    .stroke(isTracking ? Color.red : Color.accentColor, lineWidth: 2)
                    .scaleEffect(pulse ? 1.08 : 1.0)
                    .opacity(pulse ? 0.0 : 0.6)
            )
        }
        .onChange(of: isTracking) { _, tracking in
            updatePulse(tracking)
        }
        .onAppear { updatePulse(isTracking) }
    }

    private func updatePulse(_ tracking: Bool) {
        if tracking {
            withAnimation(.easeOut(duration: 1.2).repeatForever(autoreverses: false)) {
                pulse = true
            }
        } else {
            withAnimation(.default) { pulse = false }
        }
    }
}

#Preview {
    DashboardView()
}
