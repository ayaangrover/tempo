//
//  BellScheduleService.swift
//  Tempo
//
//  Created by Ayaan Grover on 3/25/26.
//

import Foundation
import Observation
import WidgetKit

@MainActor
@Observable
final class BellScheduleService {
    static let shared = BellScheduleService()

    var schedule: ScheduleResponse?
    var lunchMenu: LunchMenuResponse?
    var events: EventsResponse?
    var isLoading = false
    var error: String?
    /// True when the network failed and we're showing data saved from an earlier visit.
    var isShowingCachedData = false

    /// Which day the published data belongs to, so stale responses can be ignored.
    private var loadedDateKey: String?

    private init() {}

    func fetchData(for date: Date) async {
        let key = ScheduleCache.key(for: date)

        // Show cached data instantly when switching days, then refresh from the network.
        if loadedDateKey != key {
            loadedDateKey = key
            apply(ScheduleCache.load(for: date))
        }

        // Only show the loading spinner when we have nothing to show yet.
        // During pull-to-refresh the existing content stays visible,
        // which also prevents the scroll view from being destroyed
        // (and the refresh task from being cancelled).
        if schedule == nil && lunchMenu == nil {
            isLoading = true
        }
        error = nil
        defer {
            if loadedDateKey == key { isLoading = false }
        }

        do {
            let day = try await ScheduleAPI.day(for: date)
            // The user may have moved to another day while this was loading.
            guard loadedDateKey == key else { return }
            apply(day)
            isShowingCachedData = false

            if Calendar.current.isDateInToday(date) {
                await didLoadToday(day)
            }
        } catch is CancellationError {
            // Task was cancelled — not an actual error
        } catch let urlError as URLError where urlError.code == .cancelled {
            // Network request was cancelled — not an actual error
        } catch {
            guard loadedDateKey == key else { return }
            if schedule != nil || lunchMenu != nil {
                isShowingCachedData = true
            } else {
                self.error = error.localizedDescription
            }
        }
    }

    /// Refreshes today's data in the background (used by background app refresh).
    func refreshToday() async {
        guard let day = try? await ScheduleAPI.day(for: Date()) else { return }
        await didLoadToday(day)
    }

    private func apply(_ day: DayData?) {
        schedule = day?.schedule
        lunchMenu = day?.lunch
        events = day?.events
    }

    private func didLoadToday(_ day: DayData) async {
        if let schedule = day.schedule {
            await NotificationManager.shared.scheduleNotifications(for: schedule, date: Date())
        }
        LiveActivityManager.shared.sync(with: day.schedule)
        WidgetCenter.shared.reloadAllTimelines()
    }
}
