//
//  PeriodCustomization.swift
//  Tempo
//
//  Shared by the iOS app, watch app, and widget extensions.
//

import Foundation

/// Where data shared between the app and its extensions lives.
///
/// Widgets can only read the app's settings through an App Group, which requires a paid
/// Apple Developer account. When the group entitlement is present we use it; otherwise each
/// process falls back to its own standard defaults (widgets then show the official names).
nonisolated enum SharedStore {
    static let appGroupID = "group.com.ayaangrover.Tempo"

    static let defaults: UserDefaults = {
        if FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID) != nil,
           let groupDefaults = UserDefaults(suiteName: appGroupID) {
            return groupDefaults
        }
        return .standard
    }()
}

/// The user's personalization for one class period.
nonisolated struct PeriodCustomization: Codable, Hashable, Identifiable {
    var number: Int
    var name: String = ""
    var colorHex: String?
    var teacher: String = ""
    var room: String = ""

    var id: Int { number }

    var isCustomized: Bool {
        !name.isEmpty || colorHex != nil || !teacher.isEmpty || !room.isEmpty
    }
}

/// All seven periods' customizations, persisted as JSON.
nonisolated struct PeriodCustomizations: Codable, Hashable {
    static let periodCount = 7
    static let storageKey = "periodCustomizations"
    private static let legacyNamesKey = "customPeriodNames"

    var periods: [PeriodCustomization]

    static let empty = PeriodCustomizations(
        periods: (1...periodCount).map { PeriodCustomization(number: $0) }
    )

    func customization(for period: Period) -> PeriodCustomization? {
        guard let number = period.periodNumber, number <= periods.count else { return nil }
        let custom = periods[number - 1]
        return custom.isCustomized ? custom : nil
    }

    subscript(number: Int) -> PeriodCustomization {
        get { periods[number - 1] }
        set { periods[number - 1] = newValue }
    }

    // MARK: Persistence

    // Period views read customizations constantly, so keep a decoded copy in memory.
    private static let lock = NSLock()
    nonisolated(unsafe) private static var cached: PeriodCustomizations?

    static var current: PeriodCustomizations {
        lock.lock()
        defer { lock.unlock() }
        if let cached { return cached }
        let loaded = load(from: SharedStore.defaults)
        cached = loaded
        return loaded
    }

    static func save(_ customizations: PeriodCustomizations) {
        lock.lock()
        cached = customizations
        lock.unlock()
        if let data = try? JSONEncoder().encode(customizations) {
            SharedStore.defaults.set(data, forKey: storageKey)
        }
    }

    static func load(from defaults: UserDefaults) -> PeriodCustomizations {
        if let data = defaults.data(forKey: storageKey),
           var decoded = try? JSONDecoder().decode(PeriodCustomizations.self, from: data) {
            // Pad in case the period count ever grows.
            while decoded.periods.count < periodCount {
                decoded.periods.append(PeriodCustomization(number: decoded.periods.count + 1))
            }
            return decoded
        }

        // Migrate names saved by earlier versions of the app.
        var migrated = empty
        if let names = UserDefaults.standard.stringArray(forKey: legacyNamesKey) {
            for (index, name) in names.prefix(periodCount).enumerated() where name != "Period \(index + 1)" {
                migrated.periods[index].name = name
            }
        }
        return migrated
    }
}
