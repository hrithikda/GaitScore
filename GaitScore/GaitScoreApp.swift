//
//  GaitScoreApp.swift
//  GaitScore
//
//  Application entry point.
//

import SwiftUI

@main
struct GaitScoreApp: App {
    var body: some Scene {
        WindowGroup {
            DashboardView()
                .preferredColorScheme(.dark)
        }
    }
}
