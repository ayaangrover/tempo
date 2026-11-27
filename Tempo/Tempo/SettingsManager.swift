//
//  SettingsManager.swift
//  Tempo
//
//  Created by Ayaan Grover on 3/27/26.
//

import Foundation
import Observation
import WidgetKit

@MainActor
@Observable
final class SettingsManager {
    static let shared = SettingsManager()

    /// Name, color, teacher, and room for each of the 7 periods.
    private(set) var customizations: PeriodCustomizations

    private init() {
        customizations = PeriodCustomizations.current
    }

    func save(_ newValue: PeriodCustomizations) {
        customizations = newValue
        PeriodCustomizations.save(newValue)
        didChange()
    }

    func resetToDefaults() {
        save(.empty)
    }

    private func didChange() {
        WatchSyncManager.shared.sendCustomizations(customizations)
        WidgetCenter.shared.reloadAllTimelines()
        // Re-render the Live Activity so a renamed or recolored class shows up right away.
        LiveActivityManager.shared.sync(with: ScheduleCache.load(for: Date())?.schedule)
    }
}
