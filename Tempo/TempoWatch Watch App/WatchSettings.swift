//
//  WatchSettings.swift
//  TempoWatch Watch App
//
//  Created by Ayaan Grover on 11/8/26.
//

import Foundation
import Observation
import WatchConnectivity

/// Receives class names, colors, teachers, and rooms from the iPhone app.
@Observable
final class WatchSettings: NSObject, WCSessionDelegate {
    static let shared = WatchSettings()

    nonisolated static let customizationsKey = "periodCustomizations"

    /// Bumped whenever new customizations arrive, so views can re-render.
    private(set) var customizations = PeriodCustomizations.current

    private override init() {
        super.init()
    }

    func activate() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    private func apply(_ data: Data) {
        guard let decoded = try? JSONDecoder().decode(PeriodCustomizations.self, from: data),
              decoded != customizations else { return }
        PeriodCustomizations.save(decoded)
        customizations = decoded
    }

    // MARK: - WCSessionDelegate

    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        guard let data = session.receivedApplicationContext[Self.customizationsKey] as? Data else { return }
        Task { @MainActor in self.apply(data) }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        guard let data = applicationContext[Self.customizationsKey] as? Data else { return }
        Task { @MainActor in self.apply(data) }
    }
}
