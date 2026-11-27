//
//  NowView.swift
//  TempoWatch Watch App
//
//  Created by Ayaan Grover on 11/8/26.
//

import SwiftUI
import WatchKit

/// The glanceable "what's happening right now" page, always for today.
struct NowView: View {
    let schedule: ScheduleResponse?
    let isLoading: Bool
    let error: String?
    var retry: () async -> Void

    var body: some View {
        Group {
            if let schedule {
                // Ticks every second while active; the system throttles this in Always On.
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    NowContent(
                        schedule: schedule,
                        status: DayStatus.compute(for: schedule, at: context.date),
                        now: context.date
                    )
                }
            } else if isLoading {
                ProgressView()
            } else {
                StatusMessage(
                    symbol: "wifi.exclamationmark",
                    tint: .orange,
                    title: "No Connection",
                    subtitle: error ?? "Couldn't load today's schedule."
                ) {
                    Button("Retry") { Task { await retry() } }
                        .buttonStyle(.glassProminent)
                        .tint(.orange)
                }
            }
        }
        .navigationTitle("Now")
    }
}

// MARK: - Content

private struct NowContent: View {
    let schedule: ScheduleResponse
    let status: DayStatus
    let now: Date

    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    var body: some View {
        VStack(spacing: 6) {
            switch status {
            case .noSchool(let name):
                StatusMessage(
                    symbol: "sun.max.fill",
                    tint: .yellow,
                    title: "No School",
                    subtitle: name ?? "Enjoy your day off!"
                )

            case .afterSchool:
                StatusMessage(
                    symbol: "moon.stars.fill",
                    tint: .purple,
                    title: "School's Out",
                    subtitle: "See you next time."
                )

            case .beforeSchool(let first):
                countdownRing(
                    to: first.startDate,
                    from: nil,
                    tint: first.color,
                    caption: "until start"
                )
                periodLabel(title: first.displayName, detail: "\(schedule.title) · starts \(timeString(first.startDate))")

            case .inPeriod(let period, let next):
                countdownRing(
                    to: period.endDate,
                    from: period.startDate,
                    tint: period.color,
                    caption: "left"
                )
                periodLabel(title: period.displayName, detail: nextDetail(next))

            case .passing(let previous, let next):
                countdownRing(
                    to: next.startDate,
                    from: previous.endDate,
                    tint: .teal,
                    caption: "passing"
                )
                periodLabel(title: next.displayName, detail: "Starts \(timeString(next.startDate))")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onChange(of: status.phaseID) {
            // A gentle tap whenever the bell rings.
            WKInterfaceDevice.current().play(.notification)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Pieces

    @ViewBuilder
    private func countdownRing(to end: Date?, from start: Date?, tint: Color, caption: String) -> some View {
        let remaining = max(0, (end ?? now).timeIntervalSince(now))
        let progress: Double = {
            guard let start, let end else { return 0 }
            let total = end.timeIntervalSince(start)
            guard total > 0 else { return 1 }
            return min(1, max(0, now.timeIntervalSince(start) / total))
        }()
        let countdown = countdownString(remaining)

        ProgressRing(progress: start == nil ? 1 : progress, tint: tint) {
            VStack(spacing: 0) {
                Text(countdown)
                    .font(.system(size: 26, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                    // Digits roll downward as time ticks away. Content transitions only run
                    // inside an animation, so animate each change of the countdown string.
                    // Skip it in Always On, where updates are infrequent and should be static.
                    .contentTransition(.numericText(countsDown: true))
                    .animation(isLuminanceReduced ? nil : .snappy, value: countdown)
                Text(caption.uppercased())
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(tint)
            }
            .padding(.horizontal, 12)
        }
        .frame(width: 104, height: 104)
    }

    private func periodLabel(title: String, detail: String) -> some View {
        VStack(spacing: 1) {
            Text(title)
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(detail)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 4)
    }

    // MARK: Formatting

    private func nextDetail(_ next: Period?) -> String {
        guard let next else { return "Last period" }
        return "Next: \(next.displayName)"
    }

    private func timeString(_ date: Date?) -> String {
        date?.formatted(date: .omitted, time: .shortened) ?? ""
    }

    /// "4:05" / "1:02:30" while active; whole minutes in Always On, since it updates less often.
    private func countdownString(_ interval: TimeInterval) -> String {
        let total = Int(interval.rounded(.up))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60

        if isLuminanceReduced {
            let roundedMinutes = Int((interval / 60).rounded(.up))
            if roundedMinutes >= 60 {
                return "\(roundedMinutes / 60)h \(roundedMinutes % 60)m"
            }
            return "\(roundedMinutes) min"
        }
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%d:%02d", minutes, seconds)
    }
}

// MARK: - Progress Ring

struct ProgressRing<Content: View>: View {
    let progress: Double
    let tint: Color
    @ViewBuilder var content: Content

    private let lineWidth: CGFloat = 9

    var body: some View {
        ZStack {
            Circle()
                .stroke(tint.opacity(0.22), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    AngularGradient(
                        colors: [tint.opacity(0.55), tint],
                        center: .center,
                        startAngle: .degrees(0),
                        endAngle: .degrees(360 * max(progress, 0.01))
                    ),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 1), value: progress)
            content
        }
    }
}

// MARK: - Status Message

/// A compact centered icon + title + subtitle used for empty and error states.
struct StatusMessage<Actions: View>: View {
    let symbol: String
    let tint: Color
    let title: String
    let subtitle: String
    @ViewBuilder var actions: Actions

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 34))
                .foregroundStyle(tint.gradient)
                .symbolRenderingMode(.hierarchical)
            Text(title)
                .font(.headline)
            Text(subtitle)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(3)
            actions
                .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, 6)
    }
}

extension StatusMessage where Actions == EmptyView {
    init(symbol: String, tint: Color, title: String, subtitle: String) {
        self.init(symbol: symbol, tint: tint, title: title, subtitle: subtitle) { EmptyView() }
    }
}

#Preview {
    NowView(
        schedule: ScheduleResponse(
            date: "2026-11-09T00:00:00Z",
            code: "A",
            variant: nil,
            name: nil,
            schedule: [
                Period(start: "2026-11-08T08:00:00Z", end: "2026-11-08T23:55:00Z", name: "Period 1")
            ]
        ),
        isLoading: false,
        error: nil,
        retry: {}
    )
}
