//
//  ContentView.swift
//  Tempo
//
//  Created by Ayaan Grover on 3/25/26.
//

import SwiftUI

struct ContentView: View {
    @State private var service = BellScheduleService.shared
    @State private var settings = SettingsManager.shared
    @State private var selectedDate = Date()
    @State private var selectedTab = 0
    @State private var showingSettings = false
    @State private var showingWeek = false
    /// Which way the last day change went, so content slides in from the matching edge.
    @State private var dayDirection: Edge = .trailing

    // Compute whether we have events
    private var hasEvents: Bool {
        guard let events = service.events else { return false }
        return !events.events.isEmpty
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Date Picker Header
                DatePickerHeader(selectedDate: selectedDate, onShift: shiftDay, onPick: { selectDate($0) })

                // Tab Picker - conditionally show Events tab
                Picker("View", selection: $selectedTab) {
                    Text("Schedule").tag(0)
                    Text("Lunch").tag(1)
                    if hasEvents {
                        Text("Events").tag(2)
                    }
                }
                .pickerStyle(.segmented)
                .padding()
                .onChange(of: selectedTab) { _, _ in
                    Haptic.tap()
                }
                .onChange(of: hasEvents) { oldValue, newValue in
                    // If events disappear and we're on the events tab, switch to schedule
                    if !newValue && selectedTab == 2 {
                        selectedTab = 0
                    }
                }

                if service.isShowingCachedData {
                    Label("Offline — showing saved data", systemImage: "wifi.slash")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                        .padding(.bottom, 8)
                }

                // Content Area — swipe left/right to change days
                content
                    .id(ScheduleCache.key(for: selectedDate))
                    .transition(.asymmetric(
                        insertion: .move(edge: dayDirection).combined(with: .opacity),
                        removal: .move(edge: dayDirection == .trailing ? .leading : .trailing).combined(with: .opacity)
                    ))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                    .contentShape(Rectangle())
                    .simultaneousGesture(daySwipeGesture)
                    // Re-render period cards when class names/colors change.
                    .id(settings.customizations)
            }
            .navigationTitle("Harker Bell")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        Haptic.tap()
                        showingSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                            .imageScale(.large)
                    }
                    .accessibilityLabel("Settings")
                }

                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        Haptic.tap()
                        showingWeek = true
                    } label: {
                        Image(systemName: "calendar")
                    }
                    .accessibilityLabel("Week view")

                    Button {
                        Haptic.tap()
                        selectDate(Date())
                    } label: {
                        Text("Today")
                            .fontWeight(.semibold)
                    }
                }
            }
            .sheet(isPresented: $showingSettings) {
                SettingsView()
            }
            .sheet(isPresented: $showingWeek) {
                WeekView(selectedDate: selectedDate) { date in
                    selectDate(date)
                }
            }
        }
        .task(id: ScheduleCache.key(for: selectedDate)) {
            await service.fetchData(for: selectedDate)
        }
    }

    @ViewBuilder
    private var content: some View {
        if service.isLoading {
            ProgressView("Loading...")
        } else if let error = service.error {
            ContentUnavailableView(
                "Error",
                systemImage: "exclamationmark.triangle",
                description: Text(error)
            )
        } else {
            switch selectedTab {
            case 1:
                lunchTab
            case 2:
                eventsTab
            default:
                scheduleTab
            }
        }
    }

    @ViewBuilder
    private var scheduleTab: some View {
        if let schedule = service.schedule {
            if schedule.schedule.isEmpty {
                ContentUnavailableView(
                    "No School",
                    systemImage: "calendar.badge.exclamationmark",
                    description: Text(schedule.name ?? "No schedule for this day")
                )
            } else {
                ScheduleView(schedule: schedule, refreshAction: refresh)
            }
        } else {
            ContentUnavailableView(
                "No Schedule",
                systemImage: "calendar",
                description: Text("Select a date to view the schedule")
            )
        }
    }

    @ViewBuilder
    private var lunchTab: some View {
        if let lunchMenu = service.lunchMenu, !lunchMenu.lunch.isEmpty {
            LunchMenuView(lunchMenu: lunchMenu, refreshAction: refresh)
        } else {
            ContentUnavailableView(
                "No Lunch Menu",
                systemImage: "fork.knife",
                description: Text("No lunch menu available for this day")
            )
        }
    }

    @ViewBuilder
    private var eventsTab: some View {
        if let events = service.events {
            EventsView(events: events, refreshAction: refresh)
        } else {
            ContentUnavailableView(
                "No Events",
                systemImage: "calendar.badge.clock",
                description: Text("Select a date to view events")
            )
        }
    }

    // MARK: - Day Navigation

    private var daySwipeGesture: some Gesture {
        DragGesture(minimumDistance: 30)
            .onEnded { value in
                let horizontal = value.translation.width
                // Only count clearly sideways swipes so vertical scrolling isn't hijacked.
                guard abs(horizontal) > 80, abs(horizontal) > abs(value.translation.height) * 2 else { return }
                shiftDay(horizontal < 0 ? 1 : -1)
            }
    }

    private func refresh() async {
        await service.fetchData(for: selectedDate)
    }

    private func shiftDay(_ days: Int) {
        Haptic.tap()
        let newDate = Calendar.current.date(byAdding: .day, value: days, to: selectedDate) ?? selectedDate
        selectDate(newDate)
    }

    private func selectDate(_ date: Date) {
        guard !Calendar.current.isDate(date, inSameDayAs: selectedDate) else { return }
        dayDirection = date > selectedDate ? .trailing : .leading
        withAnimation(.snappy) {
            selectedDate = date
        }
    }
}

struct DatePickerHeader: View {
    let selectedDate: Date
    var onShift: (Int) -> Void
    var onPick: (Date) -> Void
    @State private var showingDatePicker = false
    @State private var pickerDate = Date()

    var body: some View {
        HStack {
            Button {
                onShift(-1)
            } label: {
                Image(systemName: "chevron.left")
                    .imageScale(.large)
                    .fontWeight(.semibold)
            }
            .accessibilityLabel("Previous day")

            Spacer()

            Button {
                Haptic.tap()
                pickerDate = selectedDate
                showingDatePicker = true
            } label: {
                VStack(spacing: 4) {
                    Text(selectedDate, format: .dateTime.weekday(.wide))
                        .font(.headline)
                        .fontWeight(.bold)

                    Text(selectedDate, format: .dateTime.month().day().year())
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .contentTransition(.numericText())
            }
            .foregroundStyle(.primary)

            Spacer()

            Button {
                onShift(1)
            } label: {
                Image(systemName: "chevron.right")
                    .imageScale(.large)
                    .fontWeight(.semibold)
            }
            .accessibilityLabel("Next day")
        }
        .padding()
        .background(.ultraThinMaterial)
        .sheet(isPresented: $showingDatePicker) {
            NavigationStack {
                DatePicker(
                    "Select Date",
                    selection: $pickerDate,
                    displayedComponents: [.date]
                )
                .datePickerStyle(.graphical)
                .padding()
                .navigationTitle("Select Date")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") {
                            Haptic.tap()
                            onPick(pickerDate)
                            showingDatePicker = false
                        }
                    }
                }
            }
            .presentationDetents([.medium])
        }
    }
}

#Preview {
    ContentView()
}
