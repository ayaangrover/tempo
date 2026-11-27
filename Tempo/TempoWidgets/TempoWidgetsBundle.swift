//
//  TempoWidgetsBundle.swift
//  TempoWidgets
//
//  Created by Ayaan Grover on 11/9/26.
//

import SwiftUI
import WidgetKit

@main
struct TempoWidgetsBundle: WidgetBundle {
    var body: some Widget {
        ScheduleWidget()
        TempoLiveActivity()
    }
}
