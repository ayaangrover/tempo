//
//  DayStatus.swift
//  Tempo
//
//  Shared by the iOS app, watch app, and widget extensions.
//

import Foundation

/// Where "now" falls relative to a day's periods.
nonisolated enum DayStatus: Hashable {
    case noSchool(String?)
    case beforeSchool(first: Period)
    case inPeriod(Period, next: Period?)
    case passing(previous: Period, next: Period)
    case afterSchool

    /// Identifies the current phase so UI can react (haptics, Live Activity updates) when it changes.
    var phaseID: String {
        switch self {
        case .noSchool: return "none"
        case .beforeSchool(let first): return "before-\(first.id)"
        case .inPeriod(let period, _): return "in-\(period.id)"
        case .passing(_, let next): return "passing-\(next.id)"
        case .afterSchool: return "after"
        }
    }

    /// The period happening now, if any.
    var currentPeriod: Period? {
        if case .inPeriod(let period, _) = self { return period }
        return nil
    }

    /// The next period to start, if any.
    var upcomingPeriod: Period? {
        switch self {
        case .beforeSchool(let first): return first
        case .inPeriod(_, let next): return next
        case .passing(_, let next): return next
        case .noSchool, .afterSchool: return nil
        }
    }

    /// The time span the countdown runs over: the current period, the passing gap, or nil.
    /// Before school there's no meaningful start, so only an end is provided.
    var countdownInterval: (start: Date?, end: Date)? {
        switch self {
        case .beforeSchool(let first):
            guard let start = first.startDate else { return nil }
            return (nil, start)
        case .inPeriod(let period, _):
            guard let start = period.startDate, let end = period.endDate else { return nil }
            return (start, end)
        case .passing(let previous, let next):
            guard let start = previous.endDate, let end = next.startDate else { return nil }
            return (start, end)
        case .noSchool, .afterSchool:
            return nil
        }
    }

    static func compute(for schedule: ScheduleResponse, at now: Date) -> DayStatus {
        // Pair each period with its parsed dates, dropping any that fail to parse.
        let timed = schedule.schedule
            .compactMap { period -> (period: Period, start: Date, end: Date)? in
                guard let start = period.startDate, let end = period.endDate else { return nil }
                return (period, start, end)
            }
            .sorted { $0.start < $1.start }

        guard let first = timed.first, let last = timed.last else {
            return .noSchool(schedule.name)
        }

        if now < first.start { return .beforeSchool(first: first.period) }
        if now >= last.end { return .afterSchool }

        for (index, item) in timed.enumerated() {
            let next = index + 1 < timed.count ? timed[index + 1] : nil
            if now >= item.start && now < item.end {
                return .inPeriod(item.period, next: next?.period)
            }
            if let next, now >= item.end, now < next.start {
                return .passing(previous: item.period, next: next.period)
            }
        }
        return .afterSchool
    }

    /// Every moment the status can change: each period start and end, sorted and de-duplicated.
    static func boundaries(for schedule: ScheduleResponse) -> [Date] {
        let dates = schedule.schedule.flatMap { [$0.startDate, $0.endDate] }.compactMap { $0 }
        return Array(Set(dates)).sorted()
    }
}
