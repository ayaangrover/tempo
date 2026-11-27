//
//  TempoIntents.swift
//  Tempo
//
//  Created by Ayaan Grover on 11/9/26.
//

import AppIntents
import Foundation

// Intent types are `nonisolated` because this target defaults to MainActor isolation,
// and App Intents requirements are nonisolated. (The Focus filter uses a nonisolated
// conformance instead, since `@Parameter` can't live in a `nonisolated` type.)

// MARK: - Siri & Shortcuts

nonisolated struct CurrentPeriodIntent: AppIntent {
    static let title: LocalizedStringResource = "Current Class"
    static let description = IntentDescription("Tells you which class you're in and how long is left.")

    func perform() async throws -> some IntentResult & ProvidesDialog & ReturnsValue<String> {
        let now = Date()
        let schedule = await ScheduleAPI.dayPreferringNetwork(for: now)?.schedule
        let answer = ScheduleAnswers.currentPeriod(schedule: schedule, now: now)
        return .result(value: answer, dialog: "\(answer)")
    }
}

nonisolated struct LunchTimeIntent: AppIntent {
    static let title: LocalizedStringResource = "Lunch Time"
    static let description = IntentDescription("Tells you when lunch is today and what's on the menu.")

    func perform() async throws -> some IntentResult & ProvidesDialog & ReturnsValue<String> {
        let now = Date()
        let day = await ScheduleAPI.dayPreferringNetwork(for: now)
        let answer = ScheduleAnswers.lunch(schedule: day?.schedule, menu: day?.lunch, now: now)
        return .result(value: answer, dialog: "\(answer)")
    }
}

nonisolated struct TodayScheduleIntent: AppIntent {
    static let title: LocalizedStringResource = "Today's Schedule"
    static let description = IntentDescription("Summarizes today's schedule type and school hours.")

    func perform() async throws -> some IntentResult & ProvidesDialog & ReturnsValue<String> {
        let schedule = await ScheduleAPI.dayPreferringNetwork(for: Date())?.schedule
        let answer = ScheduleAnswers.todaySummary(schedule: schedule)
        return .result(value: answer, dialog: "\(answer)")
    }
}

nonisolated struct TempoShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: CurrentPeriodIntent(),
            phrases: [
                "What period is it in \(.applicationName)",
                "What class am I in with \(.applicationName)",
                "How long is left in class with \(.applicationName)"
            ],
            shortTitle: "Current Class",
            systemImageName: "bell.fill"
        )
        AppShortcut(
            intent: LunchTimeIntent(),
            phrases: [
                "When is lunch in \(.applicationName)",
                "What's for lunch in \(.applicationName)"
            ],
            shortTitle: "Lunch Time",
            systemImageName: "fork.knife"
        )
        AppShortcut(
            intent: TodayScheduleIntent(),
            phrases: [
                "What's today's schedule in \(.applicationName)",
                "What day is it in \(.applicationName)"
            ],
            shortTitle: "Today's Schedule",
            systemImageName: "calendar"
        )
    }
}

// MARK: - Focus Filter

/// Lets a Focus (for example, a "School" Focus) silence Tempo's 5-minute bell reminders.
/// Set it up in Settings → Focus → [your Focus] → Add Filter → Tempo.
struct TempoFocusFilter: nonisolated SetFocusFilterIntent {
    nonisolated static let title: LocalizedStringResource = "Bell Reminders"
    nonisolated static let description = IntentDescription("Choose whether Tempo's period reminders are silenced while this Focus is on.")

    @Parameter(title: "Mute Bell Reminders", default: true)
    var muteBellReminders: Bool

    nonisolated var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: muteBellReminders ? "Bell reminders muted" : "Bell reminders on",
            subtitle: muteBellReminders ? "Period reminders are silenced" : "Period reminders continue as usual"
        )
    }

    nonisolated func perform() async throws -> some IntentResult {
        // Rescheduling is idempotent, so a restarted perform() is harmless.
        await NotificationManager.shared.applyFocusFilter(muteBellReminders: muteBellReminders)
        return .result()
    }
}
