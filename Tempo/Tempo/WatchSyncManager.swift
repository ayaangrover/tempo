//
//  WatchSyncManager.swift
//  Tempo
//
//  Created by Ayaan Grover on 11/8/26.
//

import Foundation
import WatchConnectivity

/// Sends the user's class names, colors, teachers, and rooms to the Apple Watch app.
final class WatchSyncManager: NSObject, WCSessionDelegate {
    static let shared = WatchSyncManager()

    nonisolated static let customizationsKey = "periodCustomizations"

    private override init() {
        super.init()
    }

    func activate() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func sendCustomizations(_ customizations: PeriodCustomizations) {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated, session.isPaired, session.isWatchAppInstalled,
              let data = try? JSONEncoder().encode(customizations) else { return }
        // Application context always delivers the latest value, even if the watch is asleep.
        try? session.updateApplicationContext([Self.customizationsKey: data])
    }

    // MARK: - WCSessionDelegate

    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        guard activationState == .activated else { return }
        Task { @MainActor in
            self.sendCustomizations(SettingsManager.shared.customizations)
        }
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}

    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        // Re-activate so we can talk to a newly paired watch.
        session.activate()
    }

    nonisolated func sessionWatchStateDidChange(_ session: WCSession) {
        Task { @MainActor in
            self.sendCustomizations(SettingsManager.shared.customizations)
        }
    }
}
