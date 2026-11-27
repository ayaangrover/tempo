//
//  ScheduleAPI.swift
//  Tempo
//
//  Shared by the iOS app, watch app, and widget extensions.
//

import Foundation

/// Talks to the Harker bell API.
nonisolated enum ScheduleAPI {
    private static let baseURL = "https://bell.dev.harker.org/api"

    static func schedule(for date: Date) async throws -> ScheduleResponse? {
        try await fetch(ScheduleResponse.self, endpoint: "schedule", date: date)
    }

    static func lunchMenu(for date: Date) async throws -> LunchMenuResponse? {
        try await fetch(LunchMenuResponse.self, endpoint: "lunchmenu", date: date)
    }

    static func events(for date: Date) async throws -> EventsResponse? {
        try await fetch(EventsResponse.self, endpoint: "events", date: date)
    }

    /// Fetches everything for a day in parallel and saves it to the offline cache.
    static func day(for date: Date, includeEvents: Bool = true) async throws -> DayData {
        async let schedule = schedule(for: date)
        async let lunch = lunchMenu(for: date)
        async let events = includeEvents ? events(for: date) : nil
        let data = try await DayData(schedule: schedule, lunch: lunch, events: events)
        ScheduleCache.save(data, for: date)
        return data
    }

    /// Returns fresh data when the network is available, otherwise whatever is cached.
    static func dayPreferringNetwork(for date: Date, includeEvents: Bool = false) async -> DayData? {
        if let fresh = try? await day(for: date, includeEvents: includeEvents) {
            return fresh
        }
        return ScheduleCache.load(for: date)
    }

    private static func fetch<T: Decodable>(_ type: T.Type, endpoint: String, date: Date) async throws -> T? {
        let components = Calendar.current.dateComponents([.year, .month, .day], from: date)
        guard let year = components.year, let month = components.month, let day = components.day,
              var urlComponents = URLComponents(string: "\(baseURL)/\(endpoint)") else {
            return nil
        }
        urlComponents.queryItems = [
            URLQueryItem(name: "year", value: "\(year)"),
            URLQueryItem(name: "month", value: "\(month)"),
            URLQueryItem(name: "day", value: "\(day)")
        ]
        guard let url = urlComponents.url else { return nil }

        var request = URLRequest(url: url)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, _) = try await URLSession.shared.data(for: request)
        // A decode failure means the API had nothing for this day, which isn't a connection error.
        return try? JSONDecoder().decode(T.self, from: data)
    }
}

/// Saves recent days to disk so the apps and widgets work offline.
nonisolated enum ScheduleCache {
    private static let prefix = "dayCache."
    private static let indexKey = "dayCacheIndex"
    private static let maxDays = 21

    static func key(for date: Date) -> String {
        let components = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", components.year ?? 0, components.month ?? 0, components.day ?? 0)
    }

    static func load(for date: Date) -> DayData? {
        guard let data = SharedStore.defaults.data(forKey: prefix + key(for: date)) else { return nil }
        return try? JSONDecoder().decode(DayData.self, from: data)
    }

    static func remove(for date: Date) {
        let defaults = SharedStore.defaults
        let dayKey = key(for: date)
        defaults.removeObject(forKey: prefix + dayKey)
        let index = (defaults.stringArray(forKey: indexKey) ?? []).filter { $0 != dayKey }
        defaults.set(index, forKey: indexKey)
    }

    static func save(_ day: DayData, for date: Date) {
        guard let data = try? JSONEncoder().encode(day) else { return }
        let defaults = SharedStore.defaults
        let dayKey = key(for: date)
        defaults.set(data, forKey: prefix + dayKey)

        // Keys sort chronologically, so trimming from the front drops the oldest days.
        var index = Set(defaults.stringArray(forKey: indexKey) ?? [])
        index.insert(dayKey)
        let sorted = index.sorted()
        for stale in sorted.dropLast(maxDays) {
            defaults.removeObject(forKey: prefix + stale)
        }
        defaults.set(Array(sorted.suffix(maxDays)), forKey: indexKey)
    }
}
