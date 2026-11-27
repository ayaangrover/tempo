//
//  WatchScheduleService.swift
//  TempoWatch Watch App
//
//  Created by Ayaan Grover on 11/8/26.
//

import Foundation
import Observation
import WidgetKit

/// Fetches schedules and lunch menus directly from the bell API so the watch
/// works without the phone nearby. Results are cached on disk for offline use.
@Observable
final class WatchScheduleService {
    static let shared = WatchScheduleService()

    private(set) var days: [String: DayData] = [:]
    private(set) var loadingKeys: Set<String> = []
    private(set) var errors: [String: String] = [:]

    private init() {}

    func day(for date: Date) -> DayData? {
        let key = ScheduleCache.key(for: date)
        return days[key] ?? ScheduleCache.load(for: date)
    }

    func isLoading(_ date: Date) -> Bool {
        loadingKeys.contains(ScheduleCache.key(for: date))
    }

    func error(for date: Date) -> String? {
        errors[ScheduleCache.key(for: date)]
    }

    /// Loads data for a date. Cached data is shown immediately while a fresh copy downloads.
    func load(_ date: Date) async {
        let key = ScheduleCache.key(for: date)
        guard !loadingKeys.contains(key) else { return }
        if days[key] == nil, let cached = ScheduleCache.load(for: date) {
            days[key] = cached
        }
        loadingKeys.insert(key)
        defer { loadingKeys.remove(key) }

        do {
            let data = try await ScheduleAPI.day(for: date, includeEvents: false)
            let changed = days[key] != data
            days[key] = data
            errors[key] = nil

            // Keep complications in step with the latest schedule.
            if changed && Calendar.current.isDateInToday(date) {
                WidgetCenter.shared.reloadAllTimelines()
            }
        } catch is CancellationError {
            // View went away — not a real error.
        } catch let urlError as URLError where urlError.code == .cancelled {
            // Request was cancelled — not a real error.
        } catch {
            // Only surface the error if we have nothing cached to show.
            if days[key] == nil {
                errors[key] = "Couldn't connect. Check your connection and try again."
            }
        }
    }
}
