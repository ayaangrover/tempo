//
//  CurrentPeriodCard.swift
//  Tempo
//
//  Created by Ayaan Grover on 3/25/26.
//

import SwiftUI
import UIKit

struct CurrentPeriodCard: View {
    let schedule: ScheduleResponse

    /// Re-render only when something can change: each bell, plus a minute before each period ends
    /// (for the "almost over" haptic). The countdown text updates itself in between.
    private var updateDates: [Date] {
        let boundaries = DayStatus.boundaries(for: schedule)
        let warnings = schedule.schedule.compactMap { $0.endDate?.addingTimeInterval(-60) }
        return Array(Set(boundaries + warnings)).sorted()
    }

    var body: some View {
        TimelineView(.explicit(updateDates)) { context in
            CurrentPeriodContent(
                status: DayStatus.compute(for: schedule, at: context.date),
                now: context.date
            )
        }
    }
}

private struct CurrentPeriodContent: View {
    let status: DayStatus
    let now: Date

    private var isEndingSoon: Bool {
        guard let end = status.currentPeriod?.endDate else { return false }
        return end.timeIntervalSince(now) <= 60
    }

    var body: some View {
        VStack(spacing: 16) {
            switch status {
            case .inPeriod(let period, let next):
                header(label: "NOW", symbol: period.symbolName, color: period.color, until: period.endDate, suffix: "left")
                periodTitle(period)
                progressBar(from: period.startDate, to: period.endDate, color: period.color)
                if let next {
                    Divider()
                    upNext(next)
                }

            case .passing(_, let next):
                header(label: "PASSING", symbol: "figure.walk", color: .teal, until: next.startDate, suffix: "to go")
                VStack(alignment: .leading, spacing: 4) {
                    Text("Head to")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    periodTitle(next)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

            case .beforeSchool(let first):
                header(label: "BEFORE SCHOOL", symbol: "sunrise.fill", color: .yellow, until: first.startDate, suffix: "until start")
                VStack(alignment: .leading, spacing: 4) {
                    Text("First up")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    periodTitle(first)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

            case .afterSchool:
                idleMessage(symbol: "moon.stars.fill", title: "School's Out", subtitle: "See you next time.")

            case .noSchool(let name):
                idleMessage(symbol: "sun.max.fill", title: "No School", subtitle: name ?? "Enjoy your day off!")
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(.ultraThinMaterial)
                .shadow(color: .black.opacity(0.1), radius: 10, y: 5)
        )
        .onChange(of: status.phaseID) {
            // Period just changed — give a noticeable tap
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        }
        .onChange(of: isEndingSoon) { _, endingSoon in
            // Haptic nudge when under 60 seconds remain
            if endingSoon {
                UINotificationFeedbackGenerator().notificationOccurred(.warning)
            }
        }
    }

    // MARK: Pieces

    private func header(label: String, symbol: String, color: Color, until end: Date?, suffix: String) -> some View {
        HStack {
            Image(systemName: symbol)
                .foregroundStyle(color)
                .imageScale(.large)

            Text(label)
                .font(.caption)
                .fontWeight(.bold)
                .foregroundStyle(color)

            Spacer()

            if let end, end > now {
                HStack(spacing: 4) {
                    Text(timerInterval: now...end, countsDown: true)
                        .monospacedDigit()
                    Text(suffix)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
    }

    private func periodTitle(_ period: Period) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(period.displayName)
                .font(.title2)
                .fontWeight(.bold)

            HStack(spacing: 6) {
                Text(period.timeRange)
                if let detail = period.detailText {
                    Text("·")
                    Text(detail)
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func progressBar(from start: Date?, to end: Date?, color: Color) -> some View {
        if let start, let end, start < end {
            ProgressView(timerInterval: start...end, countsDown: false) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
            .tint(color)
        }
    }

    private func upNext(_ next: Period) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("UP NEXT")
                    .font(.caption2)
                    .fontWeight(.semibold)
                    .foregroundStyle(.secondary)

                Text(next.displayName)
                    .font(.subheadline)
                    .fontWeight(.semibold)
            }

            Spacer()

            if let start = next.startDate {
                Text(start, style: .time)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func idleMessage(symbol: String, title: String, subtitle: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 40))
                .foregroundStyle(.purple.gradient)

            Text(title)
                .font(.headline)
                .fontWeight(.semibold)

            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }
}

#Preview {
    CurrentPeriodCard(schedule: ScheduleResponse(
        date: "2024-03-25T00:00:00Z",
        code: "A",
        variant: nil,
        name: nil,
        schedule: [
            Period(start: "2024-03-25T15:30:00Z", end: "2024-03-25T16:25:00Z", name: "Period 1"),
            Period(start: "2024-03-25T16:30:00Z", end: "2024-03-25T17:25:00Z", name: "Period 2"),
            Period(start: "2024-03-25T17:30:00Z", end: "2024-03-25T18:25:00Z", name: "Lunch"),
            Period(start: "2024-03-25T18:30:00Z", end: "2024-03-25T19:25:00Z", name: "Period 3")
        ]
    ))
    .padding()
}
