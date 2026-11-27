//
//  TempoTests.swift
//  TempoTests
//
//  Created by Ayaan Grover on 11/9/26.
//

import Foundation
import Testing
@testable import Tempo

// MARK: - Helpers

/// Builds a Pacific-time API timestamp like the bell API sends ("…Z" but really Pacific).
private func stamp(_ day: String, _ time: String) -> String {
    "\(day)T\(time):00.000Z"
}

private func pacific(_ day: String, _ time: String) -> Date {
    PacificTime.date(from: stamp(day, time))!
}

private let day = "2026-03-25"

/// Period 1 8:00–8:55, Period 2 9:00–9:55, Lunch 12:00–12:40, Period 3 12:45–13:40.
private let sampleSchedule = ScheduleResponse(
    date: stamp(day, "00:00"),
    code: "A",
    variant: nil,
    name: nil,
    schedule: [
        Period(start: stamp(day, "08:00"), end: stamp(day, "08:55"), name: "Period 1"),
        Period(start: stamp(day, "09:00"), end: stamp(day, "09:55"), name: "Period 2"),
        Period(start: stamp(day, "12:00"), end: stamp(day, "12:40"), name: "Lunch"),
        Period(start: stamp(day, "12:45"), end: stamp(day, "13:40"), name: "Period 3")
    ]
)

// MARK: - Time Parsing

@Suite("Pacific time parsing")
struct PacificTimeTests {
    @Test("A trailing Z is treated as Pacific time, not UTC")
    func zSuffixIsPacific() throws {
        let date = try #require(PacificTime.date(from: "2026-03-25T08:00:00.000Z"))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = PacificTime.timeZone
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        #expect(parts.year == 2026 && parts.month == 3 && parts.day == 25)
        #expect(parts.hour == 8 && parts.minute == 0)
    }

    @Test("Timestamps with and without fractional seconds both parse",
          arguments: ["2026-03-25T08:00:00.000Z", "2026-03-25T08:00:00Z", "2026-03-25T08:00:00"])
    func formats(_ string: String) {
        #expect(PacificTime.date(from: string) == pacific(day, "08:00"))
    }

    @Test("Garbage input returns nil")
    func invalid() {
        #expect(PacificTime.date(from: "not a date") == nil)
    }

    @Test("Period duration is computed from parsed dates")
    func duration() {
        #expect(sampleSchedule.schedule[0].durationMinutes == 55)
        #expect(sampleSchedule.schedule[2].durationMinutes == 40)
    }
}

// MARK: - Day Status

@Suite("Current period detection")
struct DayStatusTests {
    @Test("Before the first bell")
    func beforeSchool() {
        let status = DayStatus.compute(for: sampleSchedule, at: pacific(day, "07:30"))
        #expect(status == .beforeSchool(first: sampleSchedule.schedule[0]))
        #expect(status.upcomingPeriod?.name == "Period 1")
        #expect(status.currentPeriod == nil)
    }

    @Test("In a period, with the next one queued up")
    func inPeriod() {
        let status = DayStatus.compute(for: sampleSchedule, at: pacific(day, "09:30"))
        #expect(status == .inPeriod(sampleSchedule.schedule[1], next: sampleSchedule.schedule[2]))
    }

    @Test("The start of a period counts as in it; the end does not")
    func boundaries() {
        #expect(DayStatus.compute(for: sampleSchedule, at: pacific(day, "08:00")).currentPeriod?.name == "Period 1")
        #expect(DayStatus.compute(for: sampleSchedule, at: pacific(day, "08:55")).currentPeriod == nil)
    }

    @Test("Between periods is a passing period")
    func passing() {
        let status = DayStatus.compute(for: sampleSchedule, at: pacific(day, "08:57"))
        #expect(status == .passing(previous: sampleSchedule.schedule[0], next: sampleSchedule.schedule[1]))
    }

    @Test("The last period has no next period")
    func lastPeriod() {
        let status = DayStatus.compute(for: sampleSchedule, at: pacific(day, "13:00"))
        #expect(status == .inPeriod(sampleSchedule.schedule[3], next: nil))
    }

    @Test("After the final bell")
    func afterSchool() {
        #expect(DayStatus.compute(for: sampleSchedule, at: pacific(day, "15:00")) == .afterSchool)
    }

    @Test("An empty schedule means no school")
    func noSchool() {
        let holiday = ScheduleResponse(date: stamp(day, "00:00"), code: "", variant: nil, name: "Spring Break", schedule: [])
        #expect(DayStatus.compute(for: holiday, at: pacific(day, "10:00")) == .noSchool("Spring Break"))
    }

    @Test("Periods out of order are still handled")
    func unsorted() {
        let shuffled = ScheduleResponse(
            date: sampleSchedule.date, code: "A", variant: nil, name: nil,
            schedule: sampleSchedule.schedule.reversed()
        )
        #expect(DayStatus.compute(for: shuffled, at: pacific(day, "09:30")).currentPeriod?.name == "Period 2")
    }

    @Test("Boundaries are every start and end, sorted and unique")
    func boundaryList() {
        let schedule = ScheduleResponse(
            date: sampleSchedule.date, code: "A", variant: nil, name: nil,
            schedule: [
                Period(start: stamp(day, "08:00"), end: stamp(day, "09:00"), name: "Period 1"),
                Period(start: stamp(day, "09:00"), end: stamp(day, "10:00"), name: "Period 2")
            ]
        )
        #expect(DayStatus.boundaries(for: schedule) == [pacific(day, "08:00"), pacific(day, "09:00"), pacific(day, "10:00")])
    }

    @Test("Countdown runs over the passing gap")
    func passingCountdown() throws {
        let status = DayStatus.compute(for: sampleSchedule, at: pacific(day, "08:57"))
        let interval = try #require(status.countdownInterval)
        #expect(interval.start == pacific(day, "08:55"))
        #expect(interval.end == pacific(day, "09:00"))
    }
}

// MARK: - Period Customization

@Suite("Custom class names")
struct PeriodCustomizationTests {
    @Test("Period numbers are read from common name formats",
          arguments: [("Period 3", 3), ("P3", 3), ("period 7", 7), ("P1 (Late Start)", 1)])
    func periodNumber(name: String, expected: Int) {
        #expect(Period(start: "", end: "", name: name).periodNumber == expected)
    }

    @Test("Non-class periods and out-of-range numbers have no period number",
          arguments: ["Lunch", "Advisory", "Period 8", "Period 0", "Break"])
    func noPeriodNumber(name: String) {
        #expect(Period(start: "", end: "", name: name).periodNumber == nil)
    }

    @Test("Customizations are matched to their period")
    func lookup() {
        var customizations = PeriodCustomizations.empty
        customizations[3].name = "AP Chemistry"
        customizations[3].room = "204"

        let match = customizations.customization(for: Period(start: "", end: "", name: "Period 3"))
        #expect(match?.name == "AP Chemistry")
        #expect(match?.room == "204")
        #expect(customizations.customization(for: Period(start: "", end: "", name: "Period 4")) == nil)
        #expect(customizations.customization(for: Period(start: "", end: "", name: "Lunch")) == nil)
    }

    @Test("Customizations survive an encode/decode round trip")
    func codable() throws {
        var customizations = PeriodCustomizations.empty
        customizations[1] = PeriodCustomization(number: 1, name: "Calc", colorHex: "007AFF", teacher: "Mr. Kim", room: "12")
        let data = try JSONEncoder().encode(customizations)
        #expect(try JSONDecoder().decode(PeriodCustomizations.self, from: data) == customizations)
    }

    @Test("Saved customizations load from defaults")
    func loadFromDefaults() throws {
        let suite = "TempoTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        var customizations = PeriodCustomizations.empty
        customizations[2].teacher = "Ms. Lee"
        defaults.set(try JSONEncoder().encode(customizations), forKey: PeriodCustomizations.storageKey)

        #expect(PeriodCustomizations.load(from: defaults)[2].teacher == "Ms. Lee")
    }
}

// MARK: - Lunch

@Suite("Lunch menu parsing")
struct LunchTests {
    @Test("Dietary tags are split from the dish name")
    func dietaryTags() {
        let both = DietaryTags.parse("(VEG, GF) Steamed Rice")
        #expect(both.cleanName == "Steamed Rice")
        #expect(both.isVegetarian && both.isGlutenFree)

        let veg = DietaryTags.parse("(VEG) Penne")
        #expect(veg.cleanName == "Penne" && veg.isVegetarian && !veg.isGlutenFree)

        let plain = DietaryTags.parse("Garlic Bread")
        #expect(plain.cleanName == "Garlic Bread" && !plain.isVegetarian && !plain.isGlutenFree)
    }

    @Test("Favorites match the same dish regardless of tags or case")
    func favoriteNormalization() {
        #expect(LunchFavorites.normalized("(VEG) Pasta Primavera") == LunchFavorites.normalized("pasta primavera"))
    }

    @Test("Food items are split by line and blank lines dropped")
    func foodItems() {
        let item = LunchItem(place: "Main", food: "Tacos\n\n  Rice \nBeans")
        #expect(item.foodItems == ["Tacos", "Rice", "Beans"])
    }
}

// MARK: - Siri Answers

@Suite("Siri answers")
struct ScheduleAnswersTests {
    @Test("Durations read naturally")
    func durations() {
        let start = pacific(day, "08:00")
        #expect(ScheduleAnswers.duration(from: start, to: pacific(day, "08:01")) == "1 minute")
        #expect(ScheduleAnswers.duration(from: start, to: pacific(day, "08:12")) == "12 minutes")
        #expect(ScheduleAnswers.duration(from: start, to: pacific(day, "09:00")) == "1 hour")
        #expect(ScheduleAnswers.duration(from: start, to: pacific(day, "10:05")) == "2 hours 5 minutes")
    }

    @Test("Current class answer names the class and what's next")
    func currentClass() {
        let answer = ScheduleAnswers.currentPeriod(schedule: sampleSchedule, now: pacific(day, "09:30"))
        #expect(answer.contains("Period 2"))
        #expect(answer.contains("25 minutes left"))
        #expect(answer.contains("Next is Lunch"))
    }

    @Test("Lunch answer counts down before lunch and notes when it's over")
    func lunch() {
        #expect(ScheduleAnswers.lunch(schedule: sampleSchedule, menu: nil, now: pacific(day, "11:00")).contains("in 1 hour"))
        #expect(ScheduleAnswers.lunch(schedule: sampleSchedule, menu: nil, now: pacific(day, "12:10")).contains("right now"))
        #expect(ScheduleAnswers.lunch(schedule: sampleSchedule, menu: nil, now: pacific(day, "14:00")).contains("already happened"))
    }

    @Test("A missing schedule gives a helpful error")
    func offline() {
        #expect(ScheduleAnswers.currentPeriod(schedule: nil, now: .now).contains("couldn't load"))
    }
}

// MARK: - Cache

@Suite("Offline cache")
struct ScheduleCacheTests {
    @Test("Cache keys are zero-padded and sort chronologically")
    func keys() {
        var components = DateComponents()
        components.year = 2026
        components.month = 3
        components.day = 5
        let date = Calendar.current.date(from: components)!
        #expect(ScheduleCache.key(for: date) == "2026-03-05")
        #expect("2026-03-05" < "2026-11-09")
    }

    @Test("Cached days round-trip")
    func roundTrip() {
        // A far-future date so the newest-first trimming never drops it mid-test.
        let date = Calendar.current.date(from: DateComponents(year: 2099, month: 12, day: 31))!
        defer { ScheduleCache.remove(for: date) }
        let data = DayData(schedule: sampleSchedule, lunch: nil, events: nil)
        ScheduleCache.save(data, for: date)
        #expect(ScheduleCache.load(for: date) == data)
    }
}
