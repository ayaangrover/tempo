//
//  TempoActivityAttributes.swift
//  Tempo
//
//  Shared by the iOS app (which starts and updates the Live Activity)
//  and the widget extension (which draws it).
//

#if os(iOS)
import ActivityKit
import Foundation

nonisolated struct TempoActivityAttributes: ActivityAttributes {
    /// The part of the Live Activity that changes over the day.
    struct ContentState: Codable, Hashable {
        enum Kind: String, Codable, Hashable {
            case beforeSchool, inClass, passing
        }

        var kind: Kind
        /// The headline, e.g. "AP Chemistry" (or the next class during passing/before school).
        var title: String
        /// e.g. "Ms. Lee · Rm 204"
        var detail: String?
        var colorHex: String
        var symbolName: String
        /// When the countdown starts (nil before school, where there's no meaningful start).
        var start: Date?
        /// When the countdown hits zero.
        var end: Date

        /// What comes after `end`, shown once the countdown runs out and before the app can refresh.
        var nextTitle: String?
        var nextColorHex: String?
        var nextStart: Date?
        var nextEnd: Date?
    }

    /// e.g. "Day A"
    var scheduleTitle: String
}

extension TempoActivityAttributes.ContentState {
    /// Builds the Live Activity state for a moment in the school day, or nil when nothing is happening.
    init?(status: DayStatus) {
        switch status {
        case .noSchool, .afterSchool:
            return nil

        case .beforeSchool(let first):
            guard let start = first.startDate else { return nil }
            self.init(
                kind: .beforeSchool,
                title: first.displayName,
                detail: first.detailText,
                colorHex: first.colorHex,
                symbolName: "sunrise.fill",
                start: nil,
                end: start,
                nextTitle: first.displayName,
                nextColorHex: first.colorHex,
                nextStart: first.startDate,
                nextEnd: first.endDate
            )

        case .inPeriod(let period, let next):
            guard let start = period.startDate, let end = period.endDate else { return nil }
            self.init(
                kind: .inClass,
                title: period.displayName,
                detail: period.detailText,
                colorHex: period.colorHex,
                symbolName: period.symbolName,
                start: start,
                end: end,
                nextTitle: next?.displayName,
                nextColorHex: next?.colorHex,
                nextStart: next?.startDate,
                nextEnd: next?.endDate
            )

        case .passing(let previous, let next):
            guard let start = previous.endDate, let end = next.startDate else { return nil }
            self.init(
                kind: .passing,
                title: next.displayName,
                detail: next.detailText,
                colorHex: next.colorHex,
                symbolName: "figure.walk",
                start: start,
                end: end,
                nextTitle: next.displayName,
                nextColorHex: next.colorHex,
                nextStart: next.startDate,
                nextEnd: next.endDate
            )
        }
    }
}
#endif
