//
//  WatchLunchView.swift
//  TempoWatch Watch App
//
//  Created by Ayaan Grover on 11/8/26.
//

import SwiftUI

/// The lunch menu for the selected day, grouped by serving station.
struct WatchLunchView: View {
    let lunch: LunchMenuResponse?
    let isLoading: Bool
    var refresh: () async -> Void

    var body: some View {
        Group {
            if let lunch, !lunch.lunch.isEmpty {
                List {
                    ForEach(lunch.lunch) { item in
                        Section {
                            ForEach(item.foodItems, id: \.self) { food in
                                Text(food)
                                    .font(.body)
                                    .listRowBackground(
                                        RoundedRectangle(cornerRadius: 14)
                                            .fill(Color.gray.opacity(0.18))
                                    )
                            }
                        } header: {
                            Label(item.place, systemImage: "fork.knife")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.green)
                        }
                    }
                }
                .refreshable { await refresh() }
            } else if isLoading && lunch == nil {
                ProgressView()
            } else {
                StatusMessage(
                    symbol: "fork.knife",
                    tint: .green,
                    title: "No Menu",
                    subtitle: "No lunch menu for this day."
                )
            }
        }
    }
}

#Preview {
    WatchLunchView(
        lunch: LunchMenuResponse(
            date: "2026-11-09",
            lunch: [
                LunchItem(place: "Main Line", food: "Chicken Teriyaki\nSteamed Rice\nBok Choy"),
                LunchItem(place: "Salad Bar", food: "Caesar Salad\nFruit Cup")
            ]
        ),
        isLoading: false,
        refresh: {}
    )
}
