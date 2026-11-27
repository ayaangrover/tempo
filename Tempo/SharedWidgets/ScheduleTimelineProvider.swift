//
//  ScheduleTimelineProvider.swift
//  Tempo
//
//  Shared by the iOS widget extension and the watchOS complication extension.
//

import Foundation
import WidgetKit

struct ScheduleEntry: TimelineEntry {
    let date: Date
    /// Today's schedule, or nil if it couldn't be loaded.
    let schedule: ScheduleResponse?
    /// Tomorrow's schedule, used after school to preview the next day.
    var tomorrow: ScheduleResponse?

    var status: DayStatus {
        guard let schedule else { return .noSchool(nil) }
        return DayStatus.compute(for: schedule, at: date)
    }

    /// Periods that haven't ended yet at this entry's date.
    var remainingPeriods: [Period] {
        schedule?.schedule.filter { ($0.endDate ?? .distantPast) > date } ?? []
    }
}

struct ScheduleTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> ScheduleEntry {
        ScheduleEntry(date: Date(), schedule: .sample(around: Date()))
    }

    func getSnapshot(in context: Context, completion: @escaping (ScheduleEntry) -> Void) {
        let now = Date()
        // The widget gallery should always look alive, even on weekends.
        if context.isPreview {
            completion(ScheduleEntry(date: now, schedule: .sample(around: now)))
            return
        }
        completion(ScheduleEntry(date: now, schedule: ScheduleCache.load(for: now)?.schedule))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ScheduleEntry>) -> Void) {
        Task {
            completion(await Self.makeTimeline(now: Date()))
        }
    }

    static func makeTimeline(now: Date) async -> Timeline<ScheduleEntry> {
        let calendar = Calendar.current
        let startOfTomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now

        guard let today = await ScheduleAPI.dayPreferringNetwork(for: now) else {
            // Offline with nothing cached: try again soon.
            let entry = ScheduleEntry(date: now, schedule: nil)
            return Timeline(entries: [entry], policy: .after(now.addingTimeInterval(15 * 60)))
        }

        let schedule = today.schedule
        let boundaries = schedule.map(DayStatus.boundaries(for:))?.filter { $0 > now } ?? []

        // Once classes are done, show tomorrow's first period instead of a dead end.
        let lastEnd = schedule?.lastEnd ?? now
        let tomorrow = lastEnd <= startOfTomorrow
            ? await ScheduleAPI.dayPreferringNetwork(for: startOfTomorrow)?.schedule
            : nil

        // One entry now and one at every bell; the countdown text animates in between.
        let entries = ([now] + boundaries).map { date in
            ScheduleEntry(date: date, schedule: schedule, tomorrow: tomorrow)
        }

        // Fetch fresh data just after midnight for the new day.
        return Timeline(entries: entries, policy: .after(startOfTomorrow.addingTimeInterval(60)))
    }
}

// MARK: - Sample Data

extension ScheduleResponse {
    /// A realistic schedule positioned around `date`, for previews and the widget gallery.
    static func sample(around date: Date) -> ScheduleResponse {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        formatter.timeZone = PacificTime.timeZone
        formatter.locale = Locale(identifier: "en_US_POSIX")

        func stamp(_ minutes: Double) -> String {
            formatter.string(from: date.addingTimeInterval(minutes * 60)) + "Z"
        }

        // Period 2 is about a third of the way through.
        let periods: [(Double, Double, String)] = [
            (-80, -25, "Period 1"),
            (-20, 35, "Period 2"),
            (40, 80, "Lunch"),
            (85, 140, "Period 3"),
            (145, 200, "Period 4")
        ]
        return ScheduleResponse(
            date: stamp(0),
            code: "A",
            variant: nil,
            name: nil,
            schedule: periods.map { Period(start: stamp($0.0), end: stamp($0.1), name: $0.2) }
        )
    }
}
