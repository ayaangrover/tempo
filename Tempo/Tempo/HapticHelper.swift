//
//  HapticHelper.swift
//  Tempo
//
//  Created by Ayaan Grover on 3/28/26.
//

import SwiftUI
import UIKit

// MARK: - Button Haptic

enum Haptic {
    static func tap() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
}

// MARK: - Pull-to-Refresh Haptic Scroll View

/// A ScrollView wrapper that fires increasingly strong haptics as the user
/// pulls down, giving a satisfying "gradient" of feedback.
///
/// Uses a simultaneous DragGesture to track the finger directly — this gives
/// frame-by-frame updates unlike GeometryReader preferences which only fire
/// once during the pull-to-refresh rubber-band.
struct HapticScrollView<Content: View>: View {
    var refreshAction: (() async -> Void)?
    @ViewBuilder let content: Content
    @State private var lastHapticLevel = 0
    @State private var isAtTop = true
    
    init(refreshAction: (() async -> Void)? = nil, @ViewBuilder content: () -> Content) {
        self.refreshAction = refreshAction
        self.content = content()
    }
    
    var body: some View {
        ScrollView {
            content
                .background(alignment: .top) {
                    GeometryReader { geo in
                        // Track whether we're scrolled to the top
                        Color.clear
                            .onChange(of: geo.frame(in: .global).minY) { _, newValue in
                                isAtTop = newValue >= 0
                            }
                    }
                    .frame(height: 0)
                }
        }
        .ifLet(refreshAction) { view, action in
            view.refreshable { await action() }
        }
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    guard isAtTop else { return }
                    let pullDistance = max(0, value.translation.height)
                    handlePullHaptic(pullDistance: pullDistance)
                }
                .onEnded { _ in
                    lastHapticLevel = 0
                }
        )
    }
    
    private func handlePullHaptic(pullDistance: CGFloat) {
        // Each "level" is 10 points of pull
        let level = Int(pullDistance / 10)
        
        // Only fire when pulling further, not on the way back
        guard level > 0, level > lastHapticLevel else { return }
        
        lastHapticLevel = level
        
        // Ramp up: light → medium → heavy, with increasing intensity
        let style: UIImpactFeedbackGenerator.FeedbackStyle
        let intensity: CGFloat
        
        switch level {
        case 1:     style = .light;  intensity = 0.2
        case 2:     style = .light;  intensity = 0.35
        case 3:     style = .light;  intensity = 0.5
        case 4:     style = .light;  intensity = 0.7
        case 5:     style = .medium; intensity = 0.5
        case 6:     style = .medium; intensity = 0.65
        case 7:     style = .medium; intensity = 0.8
        case 8:     style = .heavy;  intensity = 0.6
        case 9:     style = .heavy;  intensity = 0.8
        default:    style = .heavy;  intensity = 1.0
        }
        
        UIImpactFeedbackGenerator(style: style).impactOccurred(intensity: intensity)
    }
}

// MARK: - Conditional Modifier Helper

extension View {
    @ViewBuilder
    func ifLet<T, Modified: View>(_ value: T?, transform: (Self, T) -> Modified) -> some View {
        if let value {
            transform(self, value)
        } else {
            self
        }
    }
}
