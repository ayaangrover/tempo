//
//  WeekView.swift
//  Tempo
//
//  Created by Ayaan Grover on 11/9/26.
//

import SwiftUI

/// A compact look at the school week: each day's schedule type and hours.
struct WeekView: View {
    let selectedDate: Date
    var onSelect: (Date) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var weekStart: Date
    @State private var days: [String: DayData] = [:]
    @State private var loading: Set<String> = []

    init(selectedDate: Date, onSelect: @escaping (Date) -> Void) {
        self.selectedDate = selectedDate
        self.onSelect = onSelect
        _weekStart = State(initialValue: Self.monday(of: selectedDate))
    }

    private var weekdays: [Date] {
        (0..<5).compactMap { Calendar.current.date(byAdding: .day, value: $0, to: weekStart) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(weekdays, id: \.self) { date in
                        Button {
                            Haptic.tap()
                            onSelect(date)
                            dismiss()
                        } label: {
                            WeekDayRow(
                                date: date,
                                schedule: days[ScheduleCache.key(for: date)]?.schedule,
                                isLoading: loading.contains(ScheduleCache.key(for: date)),
                                isSelected: Calendar.current.isDate(date, inSameDayAs: selectedDate)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                } header: {
                    weekHeader
                }
            }
            .navigationTitle("Week")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .task(id: weekStart) {
                await loadWeek()
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var weekHeader: some View {
        HStack {
            Button {
                Haptic.tap()
                shiftWeek(-1)
            } label: {
                Image(systemName: "chevron.left")
            }
            .accessibilityLabel("Previous week")

            Spacer()

            Text("Week of \(weekStart.formatted(.dateTime.month(.abbreviated).day()))")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
                .textCase(nil)

            Spacer()

            Button {
                Haptic.tap()
                shiftWeek(1)
            } label: {
                Image(systemName: "chevron.right")
            }
            .accessibilityLabel("Next week")
        }
        .padding(.bottom, 4)
    }

    private func shiftWeek(_ weeks: Int) {
        weekStart = Calendar.current.date(byAdding: .weekOfYear, value: weeks, to: weekStart) ?? weekStart
    }

    private func loadWeek() async {
        // Show anything cached right away, then refresh all five days in parallel.
        for date in weekdays {
            let key = ScheduleCache.key(for: date)
            if days[key] == nil, let cached = ScheduleCache.load(for: date) {
                days[key] = cached
            }
            loading.insert(key)
        }

        await withTaskGroup(of: (String, DayData?).self) { group in
            for date in weekdays {
                group.addTask {
                    let key = ScheduleCache.key(for: date)
                    return (key, try? await ScheduleAPI.day(for: date, includeEvents: false))
                }
            }
            for await (key, day) in group {
                if let day { days[key] = day }
                loading.remove(key)
            }
        }
    }

    private static func monday(of date: Date) -> Date {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = .current
        let start = calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? date
        return Calendar.current.startOfDay(for: start)
    }
}

private struct WeekDayRow: View {
    let date: Date
    let schedule: ScheduleResponse?
    let isLoading: Bool
    let isSelected: Bool

    private var isToday: Bool { Calendar.current.isDateInToday(date) }
    private var hasSchool: Bool { !(schedule?.schedule.isEmpty ?? true) }

    var body: some View {
        HStack(spacing: 14) {
            // Day badge
            VStack(spacing: 2) {
                Text(date, format: .dateTime.weekday(.abbreviated))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(isToday ? .orange : .secondary)
                Text(date, format: .dateTime.day())
                    .font(.title3.weight(.bold))
            }
            .frame(width: 44)

            VStack(alignment: .leading, spacing: 3) {
                if let schedule {
                    HStack(spacing: 6) {
                        Text(hasSchool ? schedule.title : "No School")
                            .font(.headline)
                        if let variant = schedule.variant, !variant.isEmpty {
                            Text(variant.capitalized)
                                .font(.caption2.weight(.semibold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(.orange.opacity(0.15), in: Capsule())
                        }
                    }
                    if hasSchool {
                        Text(formattedTimeRange(schedule.firstStart, schedule.lastEnd))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else if let name = schedule.name {
                        Text(name)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } else if isLoading {
                    Text("Loading…")
                        .foregroundStyle(.secondary)
                } else {
                    Text("Unavailable")
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            if isLoading && schedule != nil {
                ProgressView()
                    .controlSize(.small)
            } else if isSelected {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.orange)
            }
        }
        .padding(.vertical, 4)
        .opacity(schedule != nil && !hasSchool ? 0.6 : 1)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    WeekView(selectedDate: .now) { _ in }
}
