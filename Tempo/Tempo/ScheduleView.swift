//
//  ScheduleView.swift
//  Tempo
//
//  Created by Ayaan Grover on 3/25/26.
//

import SwiftUI

struct ScheduleView: View {
    let schedule: ScheduleResponse
    var refreshAction: (() async -> Void)?

    var body: some View {
        VStack(spacing: 0) {
            // Header Card
            VStack(spacing: 8) {
                Text(schedule.title)
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundStyle(.primary)

                if let variant = schedule.variant {
                    Text(variant.capitalized)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 4)
                        .background(.tertiary, in: Capsule())
                }
            }
            .frame(maxWidth: .infinity)
            .padding()
            .background(.ultraThinMaterial)

            HapticScrollView(refreshAction: refreshAction) {
                // Re-render only at bell times so the highlighted period stays current.
                TimelineView(.explicit(DayStatus.boundaries(for: schedule))) { context in
                    let currentID = DayStatus.compute(for: schedule, at: context.date).currentPeriod?.id

                    LazyVStack(spacing: 12) {
                        // Current Period Card
                        CurrentPeriodCard(schedule: schedule)
                            .padding(.top)

                        // All Periods
                        ForEach(schedule.schedule) { period in
                            PeriodCard(
                                period: period,
                                isCurrent: period.id == currentID,
                                isPast: period.endDate.map { $0 <= context.date } ?? false
                            )
                        }
                    }
                    .padding()
                }
            }
        }
    }
}

struct PeriodCard: View {
    let period: Period
    let isCurrent: Bool
    var isPast = false

    var body: some View {
        HStack(spacing: 16) {
            // Class color
            Capsule()
                .fill(period.color.gradient)
                .frame(width: 5)

            // Time indicator
            VStack(alignment: .leading, spacing: 4) {
                if let startDate = period.startDate {
                    Text(startDate, style: .time)
                        .font(.headline)
                        .fontWeight(.semibold)
                }
                if let endDate = period.endDate {
                    Text(endDate, style: .time)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 80, alignment: .leading)

            // Period info
            VStack(alignment: .leading, spacing: 4) {
                Text(period.displayName)
                    .font(.headline)
                    .fontWeight(.semibold)

                Text(period.detailText.map { "\($0) · \(period.durationMinutes) min" } ?? "\(period.durationMinutes) minutes")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if isCurrent {
                Image(systemName: "bell.fill")
                    .foregroundStyle(period.color)
                    .imageScale(.large)
                    .symbolEffect(.bounce, value: isCurrent)
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(isCurrent ? period.color.opacity(0.12) : Color(.secondarySystemBackground))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(isCurrent ? period.color : Color.clear, lineWidth: 2)
        )
        .opacity(isPast && !isCurrent ? 0.6 : 1)
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    ScheduleView(schedule: ScheduleResponse(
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
}
