//
//  NotificationManager.swift
//  Tempo
//
//  Created by Ayaan Grover on 5/11/26.
//

import Foundation
import Observation
import UserNotifications

@MainActor
@Observable
final class NotificationManager {
    static let shared = NotificationManager()

    var authorizationStatus: UNAuthorizationStatus = .notDetermined
    var notificationsEnabled = false

    private let favoriteAlertsKey = "favoriteLunchAlertsEnabled"
    private let remindersMutedKey = "bellRemindersMutedByFocus"
    private let periodPrefix = "period-"
    private let lunchPrefix = "lunch-"

    private init() {}

    /// Remind me when a starred dish is on the menu.
    var favoriteAlertsEnabled: Bool {
        get { UserDefaults.standard.object(forKey: favoriteAlertsKey) as? Bool ?? true }
        set {
            UserDefaults.standard.set(newValue, forKey: favoriteAlertsKey)
            Task { await scheduleWeekNotifications() }
        }
    }

    /// Set by the Focus filter: when true, period reminders are silenced.
    var bellRemindersMuted: Bool {
        UserDefaults.standard.bool(forKey: remindersMutedKey)
    }

    /// Request notification permissions from the user
    func requestAuthorization() async -> Bool {
        do {
            let granted = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
            await checkAuthorizationStatus()
            return granted
        } catch {
            print("Error requesting notification authorization: \(error)")
            return false
        }
    }

    /// Check current authorization status
    func checkAuthorizationStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        authorizationStatus = settings.authorizationStatus
        notificationsEnabled = settings.authorizationStatus == .authorized
    }

    /// Schedule notifications for all periods in a schedule (5 minutes before each period)
    func scheduleNotifications(for schedule: ScheduleResponse, date: Date) async {
        guard notificationsEnabled, !bellRemindersMuted else { return }

        let calendar = Calendar.current
        let now = Date()

        for period in schedule.schedule {
            guard let startDate = period.startDate,
                  let notificationDate = calendar.date(byAdding: .minute, value: -5, to: startDate),
                  notificationDate > now else { continue }

            let content = UNMutableNotificationContent()
            content.title = "Upcoming Period"
            var body = "\(period.displayName) starts in 5 minutes at \(startDate.formatted(date: .omitted, time: .shortened))"
            if let detail = period.detailText {
                body += " · \(detail)"
            }
            content.body = body
            content.sound = .default
            content.categoryIdentifier = "PERIOD_REMINDER"

            // Use the day and period name to create a unique identifier
            let dayStamp = calendar.startOfDay(for: date).timeIntervalSince1970
            let identifier = "\(periodPrefix)\(dayStamp)-\(period.name)-reminder"
            await add(identifier: identifier, content: content, at: notificationDate)
        }
    }

    /// Schedule period reminders and favorite-dish alerts for the next 7 days
    func scheduleWeekNotifications() async {
        guard notificationsEnabled else { return }

        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()

        let calendar = Calendar.current
        let today = Date()

        for dayOffset in 0..<7 {
            guard let targetDate = calendar.date(byAdding: .day, value: dayOffset, to: today),
                  let day = await ScheduleAPI.dayPreferringNetwork(for: targetDate) else { continue }

            if let schedule = day.schedule {
                await scheduleNotifications(for: schedule, date: targetDate)
            }
            if let lunch = day.lunch {
                await scheduleFavoriteLunchAlert(menu: lunch, schedule: day.schedule, date: targetDate)
            }
        }
    }

    /// Alerts 15 minutes before lunch (or at 7:30 AM if lunch time is unknown) when a starred dish is served.
    private func scheduleFavoriteLunchAlert(menu: LunchMenuResponse, schedule: ScheduleResponse?, date: Date) async {
        guard favoriteAlertsEnabled else { return }
        let favorites = LunchFavorites.shared.favorites(in: menu)
        guard !favorites.isEmpty else { return }

        let calendar = Calendar.current
        let lunchStart = schedule?.schedule.first(where: \.isLunch)?.startDate
        let fireDate = lunchStart.flatMap { calendar.date(byAdding: .minute, value: -15, to: $0) }
            ?? calendar.date(bySettingHour: 7, minute: 30, second: 0, of: date)
        guard let fireDate, fireDate > Date() else { return }

        let content = UNMutableNotificationContent()
        content.title = "A favorite is on the menu 🍽️"
        content.body = favorites.count == 1
            ? "\(favorites[0]) is being served at lunch today."
            : "\(favorites.formatted(.list(type: .and))) are being served at lunch today."
        content.sound = .default

        let identifier = "\(lunchPrefix)\(ScheduleCache.key(for: date))"
        await add(identifier: identifier, content: content, at: fireDate)
    }

    /// Called by the Focus filter when a Focus that mutes bell reminders turns on or off.
    func applyFocusFilter(muteBellReminders: Bool) async {
        UserDefaults.standard.set(muteBellReminders, forKey: remindersMutedKey)
        await checkAuthorizationStatus()

        if muteBellReminders {
            let pending = await UNUserNotificationCenter.current().pendingNotificationRequests()
            let periodIDs = pending.map(\.identifier).filter { $0.hasPrefix(periodPrefix) }
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: periodIDs)
        } else {
            await scheduleWeekNotifications()
        }
    }

    private func add(identifier: String, content: UNNotificationContent, at date: Date) async {
        let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        do {
            try await UNUserNotificationCenter.current().add(request)
        } catch {
            print("Error scheduling notification: \(error)")
        }
    }

    /// Send a test notification immediately
    func sendTestNotification() async {
        guard notificationsEnabled else { return }

        let content = UNMutableNotificationContent()
        content.title = "Test Notification"
        content.body = "This is a test notification! Your period reminders will look like this."
        content.sound = .default

        // Trigger in 2 seconds
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 2, repeats: false)
        let identifier = "test-notification-\(Date().timeIntervalSince1970)"
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)

        do {
            try await UNUserNotificationCenter.current().add(request)
        } catch {
            print("Error scheduling test notification: \(error)")
        }
    }

    /// Cancel all scheduled notifications
    func cancelAllNotifications() {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
    }

    /// Get count of pending notifications
    func getPendingNotificationCount() async -> Int {
        await UNUserNotificationCenter.current().pendingNotificationRequests().count
    }

    /// Debug: Get all pending notification details
    func debugPendingNotifications() async -> String {
        let pending = await UNUserNotificationCenter.current().pendingNotificationRequests()

        var debug = "Total: \(pending.count)\n\n"

        for (index, request) in pending.prefix(10).enumerated() {
            debug += "[\(index + 1)] \(request.identifier)\n"
            debug += "Title: \(request.content.title)\n"
            debug += "Body: \(request.content.body)\n"

            if let trigger = request.trigger as? UNCalendarNotificationTrigger,
               let nextTriggerDate = trigger.nextTriggerDate() {
                debug += "Fires: \(nextTriggerDate)\n"
            } else if let trigger = request.trigger as? UNTimeIntervalNotificationTrigger {
                debug += "Fires in: \(trigger.timeInterval)s\n"
            }
            debug += "\n"
        }

        return debug
    }
}
