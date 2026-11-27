//
//  TempoWatchApp.swift
//  TempoWatch Watch App
//
//  Created by Ayaan Grover on 11/8/26.
//

import SwiftUI

@main
struct TempoWatchApp: App {
    init() {
        // Receive custom period names from the iPhone app.
        WatchSettings.shared.activate()
    }

    var body: some Scene {
        WindowGroup {
            WatchContentView()
        }
    }
}
