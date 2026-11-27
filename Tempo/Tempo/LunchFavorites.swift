//
//  LunchFavorites.swift
//  Tempo
//
//  Created by Ayaan Grover on 11/9/26.
//

import Foundation
import Observation

/// Dishes the user has starred, so they can be reminded when they're on the menu.
@MainActor
@Observable
final class LunchFavorites {
    static let shared = LunchFavorites()

    private let storageKey = "favoriteDishes"
    private(set) var dishes: Set<String>

    private init() {
        dishes = Set(UserDefaults.standard.stringArray(forKey: storageKey) ?? [])
    }

    func isFavorite(_ food: String) -> Bool {
        dishes.contains(Self.normalized(food))
    }

    func toggle(_ food: String) {
        let key = Self.normalized(food)
        if dishes.contains(key) {
            dishes.remove(key)
        } else {
            dishes.insert(key)
        }
        UserDefaults.standard.set(Array(dishes).sorted(), forKey: storageKey)
    }

    /// Favorite dishes on a menu, using their display names.
    func favorites(in menu: LunchMenuResponse) -> [String] {
        menu.lunch
            .flatMap(\.foodItems)
            .filter { isFavorite($0) }
            .map { DietaryTags.parse($0).cleanName }
    }

    /// Menus label the same dish differently day to day ("(VEG) Pasta" vs "Pasta"),
    /// so compare on the bare, lowercased name.
    nonisolated static func normalized(_ food: String) -> String {
        DietaryTags.parse(food).cleanName
            .lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// Splits "(VEG, GF) Steamed Rice" into its name and dietary flags.
nonisolated enum DietaryTags {
    struct Parsed {
        var cleanName: String
        var isVegetarian: Bool
        var isGlutenFree: Bool
    }

    static func parse(_ food: String) -> Parsed {
        var name = food
        var isVegetarian = false
        var isGlutenFree = false

        for tag in ["(VEG, GF)", "(GF, VEG)"] where name.contains(tag) {
            isVegetarian = true
            isGlutenFree = true
            name = name.replacingOccurrences(of: tag, with: "")
        }
        if name.contains("(VEG)") {
            isVegetarian = true
            name = name.replacingOccurrences(of: "(VEG)", with: "")
        }
        if name.contains("(GF)") {
            isGlutenFree = true
            name = name.replacingOccurrences(of: "(GF)", with: "")
        }

        return Parsed(
            cleanName: name.trimmingCharacters(in: .whitespaces),
            isVegetarian: isVegetarian,
            isGlutenFree: isGlutenFree
        )
    }
}
