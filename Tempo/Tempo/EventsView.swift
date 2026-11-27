//
//  EventsView.swift
//  Tempo
//
//  Created by Ayaan Grover on 3/25/26.
//

import SwiftUI

struct EventsView: View {
    let events: EventsResponse
    var refreshAction: (() async -> Void)?
    
    var sortedEvents: [SchoolEvent] {
        events.events.sorted { event1, event2 in
            guard let date1 = event1.startDate, let date2 = event2.startDate else {
                return false
            }
            return date1 < date2
        }
    }
    
    var body: some View {
        HapticScrollView(refreshAction: refreshAction) {
            if sortedEvents.isEmpty {
                ContentUnavailableView(
                    "No Events",
                    systemImage: "calendar.badge.exclamationmark",
                    description: Text("There are no events scheduled for this day.")
                )
                .padding()
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(sortedEvents) { event in
                        EventCard(event: event)
                    }
                }
                .padding()
            }
        }
    }
}

struct EventCard: View {
    let event: SchoolEvent
    
    var body: some View {
        HStack(spacing: 12) {
            // Color indicator
            RoundedRectangle(cornerRadius: 4)
                .fill(event.categoryColor)
                .frame(width: 4)
            
            VStack(alignment: .leading, spacing: 6) {
                Text(event.name)
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundStyle(.primary)
                
                HStack(spacing: 16) {
                    Label(event.timeRange, systemImage: "clock")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    
                    Text(event.categoryName)
                        .font(.caption)
                        .foregroundStyle(event.categoryColor)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(event.categoryColor.opacity(0.1), in: Capsule())
                }
            }
            
            Spacer()
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.secondarySystemBackground))
        )
    }
}

#Preview {
    EventsView(events: EventsResponse(
        date: "2024-03-25T00:00:00Z",
        events: [
            SchoolEvent(
                name: "Spring Concert",
                start: "2024-03-25T19:00:00Z",
                end: "2024-03-25T21:00:00Z",
                category: "perfarts"
            ),
            SchoolEvent(
                name: "Basketball Game",
                start: "2024-03-25T17:00:00Z",
                end: "2024-03-25T18:30:00Z",
                category: "athspirit"
            ),
            SchoolEvent(
                name: "Math Club Meeting",
                start: "2024-03-25T15:30:00Z",
                end: "2024-03-25T16:30:00Z",
                category: "clubs"
            )
        ]
    ))
}
