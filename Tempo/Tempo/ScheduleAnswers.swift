//
//  ScheduleAnswers.swift
//  Tempo
//
//  Created by Ayaan Grover on 11/9/26.
//

import Foundation

/// Plain-language answers about the schedule, used by Siri and Shortcuts.
nonisolated enum ScheduleAnswers {
    static func currentPeriod(schedule: ScheduleResponse?, now: Date) -> String {
        guard let schedule else {
            return "I couldn't load today's schedule. Check your connection and try again."
        }

        switch DayStatus.compute(for: schedule, at: now) {
        case .noSchool(let name):
            return name.map { "There's no school today — \($0)." } ?? "There's no school today."

        case .beforeSchool(let first):
            return "School hasn't started yet. \(first.displayName) starts at \(time(first.startDate)), in \(duration(from: now, to: first.startDate))."

        case .inPeriod(let period, let next):
            var answer = "You're in \(period.displayName)"
            if let detail = period.detailText {
                answer += " (\(detail))"
            }
            answer += " until \(time(period.endDate)) — \(duration(from: now, to: period.endDate)) left."
            if let next {
                answer += " Next is \(next.displayName)."
            } else {
                answer += " It's the last period of the day."
            }
            return answer

        case .passing(_, let next):
            return "It's a passing period. \(next.displayName) starts at \(time(next.startDate)), in \(duration(from: now, to: next.startDate))."

        case .afterSchool:
            return "School's out for the day."
        }
    }

    static func lunch(schedule: ScheduleResponse?, menu: LunchMenuResponse?, now: Date) -> String {
        guard let schedule else {
            return "I couldn't load today's schedule. Check your connection and try again."
        }
        guard let lunch = schedule.schedule.first(where: \.isLunch),
              let start = lunch.startDate, let end = lunch.endDate else {
            return schedule.schedule.isEmpty ? "There's no school today." : "There's no lunch period on today's schedule."
        }

        var answer: String
        if now < start {
            answer = "Lunch is at \(time(start)), in \(duration(from: now, to: start))."
        } else if now < end {
            answer = "It's lunch right now, until \(time(end))."
        } else {
            answer = "Lunch already happened today, from \(time(start)) to \(time(end))."
        }

        // Mention a couple of main dishes if the menu is available.
        if now < end, let menu {
            let dishes = menu.lunch.first?.foodItems.prefix(2).map { DietaryTags.parse($0).cleanName } ?? []
            if !dishes.isEmpty {
                answer += " On the menu: \(dishes.formatted(.list(type: .and)))."
            }
        }
        return answer
    }

    static func todaySummary(schedule: ScheduleResponse?) -> String {
        guard let schedule else {
            return "I couldn't load today's schedule. Check your connection and try again."
        }
        guard !schedule.schedule.isEmpty, let start = schedule.firstStart, let end = schedule.lastEnd else {
            return schedule.name.map { "There's no school today — \($0)." } ?? "There's no school today."
        }
        var answer = "Today is \(schedule.title)"
        if let variant = schedule.variant, !variant.isEmpty {
            answer += " (\(variant))"
        }
        let classes = schedule.schedule.filter { $0.periodNumber != nil }.count
        answer += ". School runs \(time(start)) to \(time(end))"
        answer += classes > 0 ? " with \(classes) class\(classes == 1 ? "" : "es")." : "."
        return answer
    }

    // MARK: Formatting

    private static func time(_ date: Date?) -> String {
        date?.formatted(date: .omitted, time: .shortened) ?? "an unknown time"
    }

    /// "12 minutes", "1 hour 5 minutes", rounded up to the next minute.
    static func duration(from start: Date, to end: Date?) -> String {
        guard let end else { return "a bit" }
        let minutes = max(0, Int((end.timeIntervalSince(start) / 60).rounded(.up)))
        let hours = minutes / 60
        let remainder = minutes % 60
        let minuteText = "\(remainder) minute\(remainder == 1 ? "" : "s")"
        guard hours > 0 else { return minuteText }
        let hourText = "\(hours) hour\(hours == 1 ? "" : "s")"
        return remainder == 0 ? hourText : "\(hourText) \(minuteText)"
    }
}
