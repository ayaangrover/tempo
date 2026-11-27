//
//  LiveActivityManager.swift
//  Tempo
//
//  Created by Ayaan Grover on 11/9/26.
//

import ActivityKit
import BackgroundTasks
import Foundation

/// Starts, updates, and ends the class countdown Live Activity.
///
/// There's no push server, so the app updates the activity whenever it gets to run
/// (launch, foreground, background refresh). Between updates the activity's countdown
/// keeps ticking on its own, and it shows what's next once the countdown runs out.
@MainActor
final class LiveActivityManager {
    static let shared = LiveActivityManager()

    private let enabledKey = "liveActivityEnabled"
    /// Don't start an activity hours before school; it would expire before the day ends.
    private let maxLeadTime: TimeInterval = 60 * 60

    private init() {}

    var isEnabled: Bool {
        get { UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true }
        set {
            UserDefaults.standard.set(newValue, forKey: enabledKey)
            if newValue {
                sync(with: ScheduleCache.load(for: Date())?.schedule)
            } else {
                endAll()
            }
        }
    }

    var areActivitiesAllowed: Bool {
        ActivityAuthorizationInfo().areActivitiesEnabled
    }

    /// Brings the Live Activity in line with today's schedule right now.
    func sync(with schedule: ScheduleResponse?, now: Date = Date()) {
        // Unknown schedule (e.g. offline with no cache): leave any existing activity alone.
        guard let schedule else { return }

        let status = DayStatus.compute(for: schedule, at: now)
        guard isEnabled, areActivitiesAllowed,
              let state = TempoActivityAttributes.ContentState(status: status) else {
            endAll()
            return
        }

        let content = ActivityContent(state: state, staleDate: state.end)

        if let activity = Activity<TempoActivityAttributes>.activities.first {
            guard activity.content.state != state else { return }
            Task { await activity.update(content) }
        } else {
            if case .beforeSchool = status, state.end.timeIntervalSince(now) > maxLeadTime {
                return
            }
            _ = try? Activity.request(
                attributes: TempoActivityAttributes(scheduleTitle: schedule.title),
                content: content,
                pushType: nil
            )
        }
    }

    func endAll() {
        for activity in Activity<TempoActivityAttributes>.activities {
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
    }
}

// MARK: - Background Refresh

/// Asks iOS to wake the app around each bell so the Live Activity and widgets stay current.
/// iOS decides the actual timing, so this is best-effort.
enum BackgroundRefresh {
    static let identifier = "com.ayaangrover.Tempo.refresh"

    static func scheduleNext(now: Date = Date()) {
        let request = BGAppRefreshTaskRequest(identifier: identifier)
        request.earliestBeginDate = nextWakeDate(now: now)
        try? BGTaskScheduler.shared.submit(request)
    }

    private static func nextWakeDate(now: Date) -> Date {
        if let schedule = ScheduleCache.load(for: now)?.schedule,
           let next = DayStatus.boundaries(for: schedule).first(where: { $0 > now }) {
            return next
        }
        // Nothing left today: check again tomorrow morning.
        let calendar = Calendar.current
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now
        return calendar.date(bySettingHour: 7, minute: 0, second: 0, of: tomorrow) ?? tomorrow
    }
}
