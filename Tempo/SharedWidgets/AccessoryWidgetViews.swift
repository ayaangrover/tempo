//
//  AccessoryWidgetViews.swift
//  Tempo
//
//  Lock Screen widgets (iOS) and complications (watchOS) share these layouts.
//

import SwiftUI
import WidgetKit

// MARK: - Shared Helpers

extension DayStatus {
    /// A short all-caps label for what's happening.
    var label: String {
        switch self {
        case .inPeriod: return "NOW"
        case .passing: return "PASSING"
        case .beforeSchool: return "FIRST UP"
        case .afterSchool: return "DONE"
        case .noSchool: return "NO SCHOOL"
        }
    }

    var symbolName: String {
        switch self {
        case .inPeriod(let period, _): return period.symbolName
        case .passing: return "figure.walk"
        case .beforeSchool: return "sunrise.fill"
        case .afterSchool, .noSchool: return "moon.stars.fill"
        }
    }

    /// The period the widget should feature: the current class, or the next one.
    var featuredPeriod: Period? {
        currentPeriod ?? upcomingPeriod
    }
}

extension Period {
    /// "P3" for numbered periods, otherwise nil (callers show the period's symbol instead).
    var shortLabel: String? {
        periodNumber.map { "P\($0)" }
    }
}

/// "12:34 left" style countdown that the system animates without timeline reloads.
struct CountdownText: View {
    let from: Date
    let to: Date

    var body: some View {
        if to > from {
            Text(timerInterval: from...to, countsDown: true)
                .monospacedDigit()
        } else {
            Text("0:00")
                .monospacedDigit()
        }
    }
}

// MARK: - Circular

struct AccessoryCircularView: View {
    let entry: ScheduleEntry

    var body: some View {
        let status = entry.status
        switch status {
        case .inPeriod, .passing:
            if let interval = status.countdownInterval, let start = interval.start, start < interval.end,
               let period = status.featuredPeriod {
                ProgressView(timerInterval: start...interval.end, countsDown: true) {
                    EmptyView()
                } currentValueLabel: {
                    if case .passing = status {
                        Image(systemName: "figure.walk")
                    } else if let short = period.shortLabel {
                        Text(short)
                            .font(.system(.body, design: .rounded, weight: .bold))
                    } else {
                        Image(systemName: period.symbolName)
                    }
                }
                .progressViewStyle(.circular)
                .widgetAccentable()
            }

        case .beforeSchool(let first):
            VStack(spacing: 0) {
                Image(systemName: "sunrise.fill")
                    .font(.caption)
                    .widgetAccentable()
                if let start = first.startDate {
                    Text(start, format: .dateTime.hour(.defaultDigits(amPM: .omitted)).minute())
                        .font(.system(.caption, design: .rounded, weight: .semibold))
                        .minimumScaleFactor(0.6)
                }
            }

        case .afterSchool, .noSchool:
            ZStack {
                AccessoryWidgetBackground()
                Image(systemName: "moon.stars.fill")
                    .font(.title3)
                    .widgetAccentable()
            }
        }
    }
}

// MARK: - Rectangular

struct AccessoryRectangularView: View {
    let entry: ScheduleEntry

    var body: some View {
        let status = entry.status
        VStack(alignment: .leading, spacing: 1) {
            switch status {
            case .inPeriod(let period, let next):
                // Timer text reserves its widest possible width, so keep it trailing-aligned
                // at the end of a row where the extra space doesn't show.
                HStack(alignment: .firstTextBaseline) {
                    header(status.label, symbol: period.symbolName)
                    Spacer(minLength: 4)
                    if let end = period.endDate, end > entry.date {
                        Text(timerInterval: entry.date...end, countsDown: true)
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .multilineTextAlignment(.trailing)
                            .widgetAccentable()
                    }
                }
                Text(period.displayName)
                    .font(.headline)
                    .lineLimit(1)
                Text(next.map { "Next: \($0.displayName)" } ?? "Last class")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

            case .passing(_, let next), .beforeSchool(let next):
                header(status.label, symbol: status.symbolName)
                Text(next.displayName)
                    .font(.headline)
                    .lineLimit(1)
                if let start = next.startDate, start > entry.date {
                    Text("Starts in \(Text(timerInterval: entry.date...start, countsDown: true))")
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

            case .afterSchool, .noSchool:
                header(status.label, symbol: "moon.stars.fill")
                TomorrowSummary(tomorrow: entry.tomorrow)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func header(_ text: String, symbol: String) -> some View {
        Label(text, systemImage: symbol)
            .font(.caption2.weight(.bold))
            .widgetAccentable()
    }
}

/// "Tomorrow · Day B" / "Starts 8:00 AM", shown once the school day is over.
struct TomorrowSummary: View {
    let tomorrow: ScheduleResponse?

    var body: some View {
        if let tomorrow, !tomorrow.schedule.isEmpty, let start = tomorrow.firstStart {
            Text("Tomorrow · \(tomorrow.title)")
                .font(.headline)
                .lineLimit(1)
            Text("Starts \(start.formatted(date: .omitted, time: .shortened))")
                .font(.caption)
                .foregroundStyle(.secondary)
        } else {
            Text("School's out")
                .font(.headline)
            Text("Enjoy your time off")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Inline

struct AccessoryInlineView: View {
    let entry: ScheduleEntry

    var body: some View {
        switch entry.status {
        case .inPeriod(let period, _):
            if let end = period.endDate, end > entry.date {
                Text("\(period.displayName) · \(Text(timerInterval: entry.date...end, countsDown: true))")
            } else {
                Text(period.displayName)
            }
        case .passing(_, let next):
            Text("Next: \(next.displayName) at \(next.startDate?.formatted(date: .omitted, time: .shortened) ?? "")")
        case .beforeSchool(let first):
            Text("\(first.displayName) at \(first.startDate?.formatted(date: .omitted, time: .shortened) ?? "")")
        case .afterSchool, .noSchool:
            Text("School's out")
        }
    }
}
