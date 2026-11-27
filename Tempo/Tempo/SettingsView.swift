//
//  SettingsView.swift
//  Tempo
//
//  Created by Ayaan Grover on 3/27/26.
//

import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var settings = SettingsManager.shared
    @State private var notificationManager = NotificationManager.shared

    /// Edits are made to a draft and only saved when the user taps Done.
    @State private var draft = PeriodCustomizations.empty
    @State private var hasLoadedDraft = false
    @State private var liveActivityEnabled = LiveActivityManager.shared.isEnabled
    @State private var favoriteAlertsEnabled = NotificationManager.shared.favoriteAlertsEnabled
    @State private var showingNotificationAlert = false
    @State private var pendingNotificationCount = 0
    @State private var showingDebugInfo = false
    @State private var debugInfo = ""

    private var notificationsBinding: Binding<Bool> {
        Binding(
            get: { notificationManager.notificationsEnabled },
            set: { newValue in
                Task {
                    if newValue {
                        let granted = await notificationManager.requestAuthorization()
                        if !granted {
                            showingNotificationAlert = true
                        } else {
                            await notificationManager.scheduleWeekNotifications()
                            pendingNotificationCount = await notificationManager.getPendingNotificationCount()
                        }
                    } else {
                        notificationManager.cancelAllNotifications()
                        pendingNotificationCount = 0
                    }
                }
            }
        )
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(1...PeriodCustomizations.periodCount, id: \.self) { number in
                        NavigationLink {
                            PeriodEditorView(customization: $draft.periods[number - 1]) {
                                settings.save(draft)
                            }
                        } label: {
                            PeriodSummaryRow(customization: draft[number])
                        }
                    }
                } header: {
                    Text("Classes")
                } footer: {
                    Text("Give each period a name, color, teacher, and room. They show up throughout the app, on your Apple Watch, and in your Live Activity.")
                }

                Section {
                    Toggle(isOn: $liveActivityEnabled) {
                        Label {
                            Text("Live Activity")
                        } icon: {
                            Image(systemName: "timer")
                                .foregroundStyle(.orange)
                        }
                    }
                    .onChange(of: liveActivityEnabled) { _, newValue in
                        LiveActivityManager.shared.isEnabled = newValue
                    }
                } header: {
                    Text("Lock Screen")
                } footer: {
                    if LiveActivityManager.shared.areActivitiesAllowed {
                        Text("Shows a countdown for the current class on your Lock Screen and in the Dynamic Island during the school day.")
                    } else {
                        Text("Live Activities are turned off for Tempo in the Settings app.")
                    }
                }

                Section {
                    Toggle(isOn: notificationsBinding) {
                        NotificationToggleLabel(
                            isEnabled: notificationManager.notificationsEnabled,
                            count: pendingNotificationCount
                        )
                    }

                    if notificationManager.notificationsEnabled {
                        Toggle(isOn: $favoriteAlertsEnabled) {
                            Label {
                                Text("Favorite Dish Alerts")
                            } icon: {
                                Image(systemName: "star.fill")
                                    .foregroundStyle(.yellow)
                            }
                        }
                        .onChange(of: favoriteAlertsEnabled) { _, newValue in
                            notificationManager.favoriteAlertsEnabled = newValue
                        }

                        Button {
                            Haptic.tap()
                            Task {
                                await notificationManager.sendTestNotification()
                            }
                        } label: {
                            TestNotificationButtonLabel()
                        }

                        Button {
                            Haptic.tap()
                            Task {
                                await notificationManager.scheduleWeekNotifications()
                                pendingNotificationCount = await notificationManager.getPendingNotificationCount()
                            }
                        } label: {
                            ScheduleWeekButtonLabel()
                        }

                        Button {
                            Haptic.tap()
                            Task {
                                debugInfo = await notificationManager.debugPendingNotifications()
                                showingDebugInfo = true
                            }
                        } label: {
                            DebugButtonLabel()
                        }
                    }
                } header: {
                    Text("Notifications")
                } footer: {
                    NotificationSectionFooter(isEnabled: notificationManager.notificationsEnabled)
                }

                Section {
                    Button(role: .destructive) {
                        Haptic.tap()
                        draft = .empty
                    } label: {
                        HStack {
                            Image(systemName: "arrow.counterclockwise")
                            Text("Reset Classes to Defaults")
                        }
                    }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        Haptic.tap()
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        Haptic.tap()
                        settings.save(draft)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .onAppear {
                // onAppear also fires when returning from a class editor;
                // reloading then would throw away the edits just made.
                if !hasLoadedDraft {
                    draft = settings.customizations
                    hasLoadedDraft = true
                }
                Task {
                    pendingNotificationCount = await notificationManager.getPendingNotificationCount()
                }
            }
            .onChange(of: notificationManager.notificationsEnabled) { _, _ in
                Task {
                    pendingNotificationCount = await notificationManager.getPendingNotificationCount()
                }
            }
            .alert("Notifications Disabled", isPresented: $showingNotificationAlert) {
                Button("Open Settings", role: .cancel) {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Please enable notifications in Settings to receive period reminders.")
            }
            .alert("Notification Debug Info", isPresented: $showingDebugInfo) {
                Button("OK") {}
            } message: {
                Text(debugInfo)
            }
        }
    }
}

// MARK: - Class Rows

struct PeriodSummaryRow: View {
    let customization: PeriodCustomization

    private var color: Color {
        customization.colorHex.map(Color.init(hex:)) ?? .orange
    }

    private var subtitle: String? {
        let parts = [customization.teacher, customization.room.isEmpty ? "" : "Rm \(customization.room)"]
            .filter { !$0.isEmpty }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(color.gradient)
                .frame(width: 14, height: 14)

            VStack(alignment: .leading, spacing: 2) {
                Text(customization.name.isEmpty ? "Period \(customization.number)" : customization.name)
                    .foregroundStyle(.primary)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else if !customization.name.isEmpty {
                    Text("Period \(customization.number)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

struct PeriodEditorView: View {
    @Binding var customization: PeriodCustomization
    var onSave: () -> Void
    @Environment(\.dismiss) private var dismiss

    /// A palette that reads well in light and dark mode, offered as one-tap choices.
    private static let palette = [
        "FF9500", "FF3B30", "FF2D55", "AF52DE", "5856D6",
        "007AFF", "30B0C7", "34C759", "A2845E", "8E8E93"
    ]

    private var colorBinding: Binding<Color> {
        Binding(
            get: { customization.colorHex.map(Color.init(hex:)) ?? .orange },
            set: { customization.colorHex = $0.hexString() }
        )
    }

    var body: some View {
        Form {
            Section("Name") {
                TextField("Period \(customization.number)", text: $customization.name, prompt: Text("e.g., AP Physics"))
                    .textInputAutocapitalization(.words)
            }

            Section("Color") {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 5), spacing: 12) {
                    ForEach(Self.palette, id: \.self) { hex in
                        Button {
                            Haptic.tap()
                            customization.colorHex = hex
                        } label: {
                            Circle()
                                .fill(Color(hex: hex).gradient)
                                .frame(width: 36, height: 36)
                                .overlay {
                                    if customization.colorHex == hex {
                                        Image(systemName: "checkmark")
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(.white)
                                    }
                                }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Color \(hex)")
                        .accessibilityAddTraits(customization.colorHex == hex ? .isSelected : [])
                    }
                }
                .padding(.vertical, 4)

                ColorPicker("Custom Color", selection: colorBinding, supportsOpacity: false)

                if customization.colorHex != nil {
                    Button("Use Default Color") {
                        customization.colorHex = nil
                    }
                }
            }

            Section("Details") {
                TextField("Teacher", text: $customization.teacher, prompt: Text("e.g., Ms. Lee"))
                    .textInputAutocapitalization(.words)
                TextField("Room", text: $customization.room, prompt: Text("e.g., 204"))
            }
        }
        .navigationTitle(customization.name.isEmpty ? "Period \(customization.number)" : customization.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    Haptic.tap()
                    onSave()
                    dismiss()
                }
                .fontWeight(.semibold)
            }
        }
    }
}

struct NotificationSectionFooter: View {
    let isEnabled: Bool
    
    var body: some View {
        if isEnabled {
            Text("Notifications for the next 7 days are automatically scheduled when you open the app each day. Tap 'Schedule Next 7 Days' to manually refresh.")
                .font(.caption)
        } else {
            Text("Get notified 5 minutes before each period starts")
                .font(.caption)
        }
    }
}

struct NotificationToggleLabel: View {
    let isEnabled: Bool
    let count: Int
    
    var body: some View {
        HStack {
            Image(systemName: "bell.badge.fill")
                .foregroundStyle(.orange)
                .imageScale(.medium)
            VStack(alignment: .leading, spacing: 2) {
                Text("Period Reminders")
                if isEnabled {
                    Text("\(count) scheduled")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}


struct TestNotificationButtonLabel: View {
    var body: some View {
        HStack {
            Image(systemName: "bell.circle.fill")
                .foregroundStyle(.blue)
            Text("Send Test Notification")
            Spacer()
            Text("2 sec")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

struct ScheduleWeekButtonLabel: View {
    var body: some View {
        HStack {
            Image(systemName: "calendar.badge.clock")
                .foregroundStyle(.green)
            Text("Schedule Next 7 Days")
        }
    }
}

struct DebugButtonLabel: View {
    var body: some View {
        HStack {
            Image(systemName: "ladybug.fill")
                .foregroundStyle(.purple)
            Text("Debug Notifications")
        }
    }
}

#Preview {
    SettingsView()
}
