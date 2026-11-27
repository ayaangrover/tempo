//
//  LunchMenuView.swift
//  Tempo
//
//  Created by Ayaan Grover on 3/25/26.
//

import SwiftUI

struct LunchMenuView: View {
    let lunchMenu: LunchMenuResponse
    var refreshAction: (() async -> Void)?
    
    var body: some View {
        HapticScrollView(refreshAction: refreshAction) {
            LazyVStack(spacing: 16) {
                ForEach(lunchMenu.lunch) { item in
                    LunchItemCard(item: item)
                }
            }
            .padding()
        }
    }
}

struct LunchItemCard: View {
    let item: LunchItem
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Location header
            HStack {
                Image(systemName: "fork.knife")
                    .foregroundStyle(.orange)
                    .imageScale(.large)
                
                Text(item.place)
                    .font(.headline)
                    .fontWeight(.semibold)
                
                Spacer()
            }
            
            Divider()
            
            // Food items
            VStack(alignment: .leading, spacing: 8) {
                ForEach(item.foodItems, id: \.self) { food in
                    FoodItemRow(food: food)
                }
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.secondarySystemBackground))
        )
    }
}

struct FoodItemRow: View {
    let food: String
    @State private var favorites = LunchFavorites.shared

    private var dietaryInfo: DietaryTags.Parsed { DietaryTags.parse(food) }
    private var isFavorite: Bool { favorites.isFavorite(food) }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "circle.fill")
                .font(.system(size: 6))
                .foregroundStyle(.secondary)
                .padding(.top, 6)
            
            VStack(alignment: .leading, spacing: 6) {
                Text(dietaryInfo.cleanName)
                    .font(.body)
                    .foregroundStyle(.primary)
                
                // Dietary badges
                if dietaryInfo.isVegetarian || dietaryInfo.isGlutenFree {
                    HStack(spacing: 6) {
                        if dietaryInfo.isVegetarian {
                            HStack(spacing: 4) {
                                Image(systemName: "leaf.fill")
                                    .font(.system(size: 10))
                                Text("VEG")
                                    .font(.system(size: 11, weight: .semibold))
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(
                                Capsule()
                                    .fill(Color.green.gradient)
                            )
                        }
                        
                        if dietaryInfo.isGlutenFree {
                            HStack(spacing: 4) {
                                Image(systemName: "circle.slash")
                                    .font(.system(size: 10))
                                Text("GF")
                                    .font(.system(size: 11, weight: .semibold))
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(
                                Capsule()
                                    .fill(Color.blue.gradient)
                            )
                        }
                    }
                }
            }

            Spacer(minLength: 8)

            Button {
                Haptic.tap()
                favorites.toggle(food)
            } label: {
                Image(systemName: isFavorite ? "star.fill" : "star")
                    .foregroundStyle(isFavorite ? .yellow : .secondary)
                    .symbolEffect(.bounce, value: isFavorite)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isFavorite ? "Remove \(dietaryInfo.cleanName) from favorites" : "Add \(dietaryInfo.cleanName) to favorites")
        }
    }
}

#Preview {
    LunchMenuView(lunchMenu: LunchMenuResponse(
        date: "2024-03-25T00:00:00Z",
        lunch: [
            LunchItem(place: "Main Line", food: "(VEG) Vegetable Stir Fry\n(GF) Grilled Chicken\n(VEG, GF) Steamed Rice\nMixed Vegetables"),
            LunchItem(place: "Pasta Bar", food: "(VEG) Penne with Marinara\n(GF) Gluten-Free Pasta\nGarlic Bread"),
            LunchItem(place: "Salad Bar", food: "(VEG, GF) Fresh Garden Salad\n(GF) Assorted Dressings")
        ]
    ))
}
