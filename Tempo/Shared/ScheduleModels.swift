//
//  ScheduleModels.swift
//  Tempo
//
//  Shared by the iOS app, watch app, and widget extensions.
//

import Foundation
import SwiftUI

// MARK: - Pacific Time Parsing

/// The API sends times with a "Z" suffix but the values are actually Pacific Time.
/// We strip the "Z" and parse in America/Los_Angeles so Date objects are correct.
nonisolated enum PacificTime {
    static let timeZone = TimeZone(identifier: "America/Los_Angeles")!

    private static let fractionalFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSS"
        formatter.timeZone = timeZone
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return formatter
    }()

    private static let simpleFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        formatter.timeZone = timeZone
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return formatter
    }()

    static func date(from string: String) -> Date? {
        let cleaned = string.replacingOccurrences(of: "Z", with: "")
        return fractionalFormatter.date(from: cleaned) ?? simpleFormatter.date(from: cleaned)
    }
}

/// Formats a start/end pair like "8:00 – 8:55 AM".
nonisolated func formattedTimeRange(_ start: Date?, _ end: Date?) -> String {
    guard let start, let end, start <= end else { return "" }
    return (start..<end).formatted(.interval.hour().minute())
}

// MARK: - Schedule

nonisolated struct ScheduleResponse: Codable, Hashable {
    let date: String
    let code: String
    let variant: String?
    let name: String?
    let schedule: [Period]

    /// A human-friendly title for the day, e.g. "Day A" or a special schedule name.
    var title: String {
        if let name, !name.isEmpty { return name }
        return "Day \(code)"
    }

    var firstStart: Date? { schedule.compactMap(\.startDate).min() }
    var lastEnd: Date? { schedule.compactMap(\.endDate).max() }
}

nonisolated struct Period: Codable, Identifiable, Hashable {
    let start: String
    let end: String
    let name: String

    var id: String { start + end + name }

    var startDate: Date? { PacificTime.date(from: start) }
    var endDate: Date? { PacificTime.date(from: end) }

    var duration: TimeInterval {
        guard let startDate, let endDate else { return 0 }
        return endDate.timeIntervalSince(startDate)
    }

    var durationMinutes: Int { Int(duration / 60) }

    var timeRange: String { formattedTimeRange(startDate, endDate) }

    /// The class number (1–7) for names like "Period 3" or "P3", if any.
    var periodNumber: Int? {
        let lowered = name.lowercased()
        guard lowered.contains("period") || lowered.hasPrefix("p") else { return nil }
        let digits = name.components(separatedBy: CharacterSet.decimalDigits.inverted).joined()
        guard let number = Int(digits), (1...PeriodCustomizations.periodCount).contains(number) else { return nil }
        return number
    }

    // MARK: Customization

    private var customization: PeriodCustomization? {
        PeriodCustomizations.current.customization(for: self)
    }

    /// The user's custom class name, or the original name.
    var displayName: String {
        if let custom = customization?.name, !custom.isEmpty { return custom }
        return name
    }

    /// "Ms. Lee · Rm 204", or nil when neither is set.
    var detailText: String? {
        guard let customization else { return nil }
        let parts = [customization.teacher, customization.room.isEmpty ? "" : "Rm \(customization.room)"]
            .filter { !$0.isEmpty }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// The user's chosen color for this class, or a default based on the kind of period.
    var color: Color {
        if let hex = customization?.colorHex { return Color(hex: hex) }
        return defaultColor
    }

    var colorHex: String {
        customization?.colorHex ?? defaultColorHex
    }

    private var defaultColor: Color { Color(hex: defaultColorHex) }

    private var defaultColorHex: String {
        let lowered = name.lowercased()
        if lowered.contains("lunch") { return "34C759" } // green
        if lowered.contains("break") || lowered.contains("passing") || lowered.contains("snack") { return "30B0C7" } // teal
        if lowered.contains("advisory") || lowered.contains("assembly") || lowered.contains("meeting")
            || lowered.contains("office") || lowered.contains("clubs") { return "AF52DE" } // purple
        return "FF9500" // orange
    }

    var symbolName: String {
        let lowered = name.lowercased()
        if lowered.contains("lunch") { return "fork.knife" }
        if lowered.contains("break") || lowered.contains("snack") { return "cup.and.saucer.fill" }
        if lowered.contains("advisory") || lowered.contains("meeting") { return "person.3.fill" }
        if lowered.contains("assembly") { return "music.mic" }
        return "bell.fill"
    }

    var isLunch: Bool { name.lowercased().contains("lunch") }
}

// MARK: - Lunch Menu

nonisolated struct LunchMenuResponse: Codable, Hashable {
    let date: String
    let lunch: [LunchItem]
}

nonisolated struct LunchItem: Codable, Identifiable, Hashable {
    let place: String
    let food: String

    var id: String { place + food }

    var foodItems: [String] {
        food.split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }
}

// MARK: - Events

nonisolated struct EventsResponse: Codable, Hashable {
    let date: String
    let events: [SchoolEvent]
}

nonisolated struct SchoolEvent: Codable, Identifiable, Hashable {
    let name: String
    let start: String
    let end: String
    let category: String

    var id: String { start + end + name }

    var startDate: Date? { PacificTime.date(from: start) }
    var endDate: Date? { PacificTime.date(from: end) }

    var timeRange: String { formattedTimeRange(startDate, endDate) }

    var categoryColor: Color {
        switch category {
        case "schoolwide": return Color(hex: "EA4335") // Red
        case "academics": return Color(hex: "FA7B17") // Orange
        case "important": return Color(hex: "FBBC04") // Yellow
        case "athspirit": return Color(hex: "0F9D58") // Green
        case "extra": return Color(hex: "00C3A6") // Teal
        case "perfarts": return Color(hex: "1A73E8") // Blue
        case "clubs": return Color(hex: "A142F4") // Purple
        case "special": return Color(hex: "F538A0") // Pink
        case "info": return Color(hex: "9AA0A6") // Gray
        default: return Color(hex: "795548") // Brown
        }
    }

    var categoryName: String {
        switch category {
        case "schoolwide": return "Schoolwide"
        case "academics": return "Academics"
        case "important": return "Important Events"
        case "athspirit": return "Athletics & Spirit"
        case "extra": return "Other Departments"
        case "perfarts": return "Performing Arts"
        case "clubs": return "Clubs"
        case "special": return "Special Events"
        case "info": return "Schedule Info"
        default: return "Other"
        }
    }
}

// MARK: - Day Data

/// Everything shown for a single calendar day.
nonisolated struct DayData: Codable, Hashable {
    var schedule: ScheduleResponse?
    var lunch: LunchMenuResponse?
    var events: EventsResponse?
}

// MARK: - Color Helpers

extension Color {
    nonisolated init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }

    /// A 6-digit RGB hex string for persisting user-picked colors.
    func hexString() -> String {
        let resolved = resolve(in: EnvironmentValues())
        let r = Int((max(0, min(1, resolved.red)) * 255).rounded())
        let g = Int((max(0, min(1, resolved.green)) * 255).rounded())
        let b = Int((max(0, min(1, resolved.blue)) * 255).rounded())
        return String(format: "%02X%02X%02X", r, g, b)
    }
}
