//
//  TempoLiveActivity.swift
//  TempoWidgets
//
//  Created by Ayaan Grover on 11/9/26.
//

import ActivityKit
import SwiftUI
import WidgetKit

struct TempoLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TempoActivityAttributes.self) { context in
            LiveActivityLockScreenView(
                display: LiveActivityDisplay.make(state: context.state, isStale: context.isStale),
                scheduleTitle: context.attributes.scheduleTitle
            )
            .activityBackgroundTint(Color.black.opacity(0.35))
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let display = LiveActivityDisplay.make(state: context.state, isStale: context.isStale)

            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(display.label, systemImage: display.symbol)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(display.color)
                        .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    display.timerText
                        .font(.system(.title3, design: .rounded, weight: .semibold))
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: 90, alignment: .trailing)
                        .padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(display.title)
                        .font(.headline)
                        .lineLimit(1)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 6) {
                        display.progressBar
                        if let next = display.nextLine {
                            Text(next)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(.horizontal, 4)
                }
            } compactLeading: {
                Image(systemName: display.symbol)
                    .foregroundStyle(display.color)
            } compactTrailing: {
                display.timerText
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(display.color)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 48)
            } minimal: {
                if let range = display.progressRange {
                    ProgressView(timerInterval: range, countsDown: true) {
                        EmptyView()
                    } currentValueLabel: {
                        Image(systemName: display.symbol)
                            .font(.caption2)
                    }
                    .progressViewStyle(.circular)
                    .tint(display.color)
                } else {
                    Image(systemName: display.symbol)
                        .foregroundStyle(display.color)
                }
            }
            .keylineTint(display.color)
        }
    }
}

// MARK: - Display Model

/// Decides what to show from the activity state, including after the countdown runs out
/// (the activity goes stale) but before the app has had a chance to update it.
struct LiveActivityDisplay {
    var label: String
    var title: String
    var detail: String?
    var color: Color
    var symbol: String
    var timerStart: Date?
    var timerEnd: Date?
    var caption: String
    var nextLine: String?

    static func make(state: TempoActivityAttributes.ContentState, isStale: Bool) -> LiveActivityDisplay {
        let color = Color(hex: state.colorHex)
        let nextColor = state.nextColorHex.map(Color.init(hex:)) ?? color

        switch (state.kind, isStale) {
        case (.inClass, false):
            return LiveActivityDisplay(label: "NOW", title: state.title, detail: state.detail, color: color, symbol: state.symbolName,
                      timerStart: state.start, timerEnd: state.end, caption: "left",
                      nextLine: Self.upNext(state.nextTitle, at: state.nextStart))

        case (.inClass, true):
            // Class ended; we're likely in the passing period before the next one.
            if let nextTitle = state.nextTitle {
                return LiveActivityDisplay(label: "UP NEXT", title: nextTitle, detail: nil, color: nextColor, symbol: "figure.walk",
                          timerStart: state.end, timerEnd: state.nextStart, caption: "until class", nextLine: nil)
            } else {
                return LiveActivityDisplay(label: "DONE", title: "Classes are over", detail: nil, color: .purple, symbol: "moon.stars.fill",
                          timerStart: nil, timerEnd: nil, caption: "", nextLine: nil)
            }

        case (.passing, false), (.beforeSchool, false):
            let isPassing = state.kind == .passing
            return LiveActivityDisplay(label: isPassing ? "PASSING" : "FIRST UP", title: state.title, detail: state.detail, color: color,
                      symbol: state.symbolName, timerStart: state.start, timerEnd: state.end,
                      caption: isPassing ? "until class" : "until start", nextLine: state.detail)

        case (.passing, true), (.beforeSchool, true):
            // The class we were counting down to has started.
            return LiveActivityDisplay(label: "NOW", title: state.nextTitle ?? state.title, detail: state.detail, color: nextColor,
                      symbol: "bell.fill", timerStart: state.nextStart, timerEnd: state.nextEnd, caption: "left",
                      nextLine: nil)
        }
    }

    init(label: String, title: String, detail: String?, color: Color, symbol: String,
         timerStart: Date?, timerEnd: Date?, caption: String, nextLine: String?) {
        self.label = label
        self.title = title
        self.detail = detail
        self.color = color
        self.symbol = symbol
        self.timerStart = timerStart
        self.timerEnd = timerEnd
        self.caption = caption
        self.nextLine = nextLine
    }

    private static func upNext(_ title: String?, at start: Date?) -> String? {
        guard let title else { return nil }
        guard let start else { return "Up next: \(title)" }
        return "Up next: \(title) · \(start.formatted(date: .omitted, time: .shortened))"
    }

    /// The range the progress bar fills over, when there's a real start.
    var progressRange: ClosedRange<Date>? {
        guard let timerStart, let timerEnd, timerStart < timerEnd else { return nil }
        return timerStart...timerEnd
    }

    /// A live countdown. Starts from "now" so it never shows more time than is actually left.
    @ViewBuilder
    var timerText: some View {
        if let timerEnd, timerEnd > Date() {
            Text(timerInterval: Date()...timerEnd, countsDown: true)
                .monospacedDigit()
        } else {
            Text("—")
        }
    }

    @ViewBuilder
    var progressBar: some View {
        if let range = progressRange {
            ProgressView(timerInterval: range, countsDown: false) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
            .tint(color)
        }
    }
}

// MARK: - Lock Screen

struct LiveActivityLockScreenView: View {
    let display: LiveActivityDisplay
    let scheduleTitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 12) {
                Image(systemName: display.symbol)
                    .font(.title3)
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(display.color.gradient, in: Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text("\(display.label) · \(scheduleTitle)")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(display.color)
                    Text(display.title)
                        .font(.headline)
                        .lineLimit(1)
                    if let detail = display.detail, display.nextLine != detail {
                        Text(detail)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 0) {
                    display.timerText
                        .font(.system(.title, design: .rounded, weight: .semibold))
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: 120, alignment: .trailing)
                    if !display.caption.isEmpty {
                        Text(display.caption)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            display.progressBar

            if let next = display.nextLine {
                Text(next)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(16)
    }
}

// MARK: - Previews

extension TempoActivityAttributes {
    fileprivate static let preview = TempoActivityAttributes(scheduleTitle: "Day A")
}

extension TempoActivityAttributes.ContentState {
    fileprivate static let inClass = TempoActivityAttributes.ContentState(
        kind: .inClass,
        title: "AP Chemistry",
        detail: "Ms. Lee · Rm 204",
        colorHex: "007AFF",
        symbolName: "bell.fill",
        start: .now.addingTimeInterval(-20 * 60),
        end: .now.addingTimeInterval(35 * 60),
        nextTitle: "Lunch",
        nextColorHex: "34C759",
        nextStart: .now.addingTimeInterval(40 * 60),
        nextEnd: .now.addingTimeInterval(80 * 60)
    )

    fileprivate static let passing = TempoActivityAttributes.ContentState(
        kind: .passing,
        title: "Lunch",
        detail: nil,
        colorHex: "34C759",
        symbolName: "figure.walk",
        start: .now.addingTimeInterval(-60),
        end: .now.addingTimeInterval(4 * 60),
        nextTitle: "Lunch",
        nextColorHex: "34C759",
        nextStart: .now.addingTimeInterval(4 * 60),
        nextEnd: .now.addingTimeInterval(44 * 60)
    )
}

#Preview("Lock Screen", as: .content, using: TempoActivityAttributes.preview) {
    TempoLiveActivity()
} contentStates: {
    TempoActivityAttributes.ContentState.inClass
    TempoActivityAttributes.ContentState.passing
}

#Preview("Island Expanded", as: .dynamicIsland(.expanded), using: TempoActivityAttributes.preview) {
    TempoLiveActivity()
} contentStates: {
    TempoActivityAttributes.ContentState.inClass
}

#Preview("Island Compact", as: .dynamicIsland(.compact), using: TempoActivityAttributes.preview) {
    TempoLiveActivity()
} contentStates: {
    TempoActivityAttributes.ContentState.inClass
}
