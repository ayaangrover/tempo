//
//  TempoApp.swift
//  Tempo
//
//  Created by Ayaan Grover on 3/25/26.
//

import SwiftUI
import UserNotifications

@main
struct TempoApp: App {
    @State private var notificationManager = NotificationManager.shared
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // Set up notification delegate
        UNUserNotificationCenter.current().delegate = NotificationDelegate.shared

        // Keep the Apple Watch app's class names and colors in sync
        WatchSyncManager.shared.activate()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .task {
                    // Check notification authorization status on launch
                    await notificationManager.checkAuthorizationStatus()

                    // Auto-schedule next 7 days if notifications are enabled
                    if notificationManager.notificationsEnabled {
                        await notificationManager.scheduleWeekNotifications()
                    }
                }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                // Catch the Live Activity up with anything that changed while we were away.
                LiveActivityManager.shared.sync(with: ScheduleCache.load(for: Date())?.schedule)
            case .background:
                BackgroundRefresh.scheduleNext()
            default:
                break
            }
        }
        .backgroundTask(.appRefresh(BackgroundRefresh.identifier)) {
            await BellScheduleService.shared.refreshToday()
            await BackgroundRefresh.scheduleNext()
        }
    }
}

// Delegate to handle notification presentation while app is in foreground
class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationDelegate()

    // This allows notifications to be shown even when app is in foreground
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        // Show banner, play sound, and update badge even when app is open
        completionHandler([.banner, .sound, .badge])
    }

    // Handle notification tap
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        completionHandler()
    }
}
