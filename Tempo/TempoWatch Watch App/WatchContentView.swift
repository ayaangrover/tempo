//
//  WatchContentView.swift
//  TempoWatch Watch App
//
//  Created by Ayaan Grover on 11/8/26.
//

import SwiftUI
import WatchKit

/// Vertical pages, scrolled with the Digital Crown:
/// 1. Now — live countdown for today
/// 2. Schedule — all periods for the selected day
/// 3. Lunch — the menu for the selected day
struct WatchContentView: View {
    private enum Page: Hashable {
        case now, schedule, lunch
    }

    @State private var service = WatchScheduleService.shared
    @State private var selectedDate = Date()
    @State private var page: Page = .now
    @State private var today = Calendar.current.startOfDay(for: .now)
    @Environment(\.scenePhase) private var scenePhase

    private var selectedDay: DayData? { service.day(for: selectedDate) }

    var body: some View {
        NavigationStack {
            TabView(selection: $page) {
                NowView(
                    schedule: service.day(for: today)?.schedule,
                    isLoading: service.isLoading(today),
                    error: service.error(for: today),
                    retry: { await service.load(today) }
                )
                .containerBackground(Color.orange.gradient.opacity(0.35), for: .tabView)
                .tag(Page.now)

                WatchScheduleView(
                    date: selectedDate,
                    schedule: selectedDay?.schedule,
                    isLoading: service.isLoading(selectedDate),
                    error: service.error(for: selectedDate),
                    refresh: { await service.load(selectedDate) }
                )
                .navigationTitle(dateTitle)
                .toolbar { dateToolbar }
                .containerBackground(Color.blue.gradient.opacity(0.3), for: .tabView)
                .tag(Page.schedule)

                WatchLunchView(
                    lunch: selectedDay?.lunch,
                    isLoading: service.isLoading(selectedDate),
                    refresh: { await service.load(selectedDate) }
                )
                .navigationTitle(dateTitle)
                .toolbar { dateToolbar }
                .containerBackground(Color.green.gradient.opacity(0.3), for: .tabView)
                .tag(Page.lunch)
            }
            .tabViewStyle(.verticalPage)
            // Re-render when new class names/colors arrive from the iPhone.
            .id(WatchSettings.shared.customizations)
        }
        .task(id: today) {
            await service.load(today)
        }
        .task(id: selectedDate) {
            await service.load(selectedDate)
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            // Roll over to the new day if the app was left open overnight.
            let start = Calendar.current.startOfDay(for: .now)
            if start != today {
                if Calendar.current.isDate(selectedDate, inSameDayAs: today) {
                    selectedDate = .now
                }
                today = start
            }
            Task {
                await service.load(today)
                await service.load(selectedDate)
            }
        }
    }

    // MARK: - Date Navigation

    private var dateTitle: String {
        let calendar = Calendar.current
        if calendar.isDateInToday(selectedDate) { return "Today" }
        if calendar.isDateInTomorrow(selectedDate) { return "Tomorrow" }
        if calendar.isDateInYesterday(selectedDate) { return "Yesterday" }
        return selectedDate.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
    }

    @ToolbarContentBuilder
    private var dateToolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .bottomBar) {
            Button {
                shiftDate(by: -1)
            } label: {
                Image(systemName: "chevron.left")
            }
            .accessibilityLabel("Previous day")

            Spacer()

            if !Calendar.current.isDateInToday(selectedDate) {
                Button {
                    WKInterfaceDevice.current().play(.click)
                    selectedDate = .now
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                }
                .accessibilityLabel("Go to today")
            }

            Spacer()

            Button {
                shiftDate(by: 1)
            } label: {
                Image(systemName: "chevron.right")
            }
            .accessibilityLabel("Next day")
        }
    }

    private func shiftDate(by days: Int) {
        WKInterfaceDevice.current().play(.click)
        selectedDate = Calendar.current.date(byAdding: .day, value: days, to: selectedDate) ?? selectedDate
    }
}

#Preview {
    WatchContentView()
}
