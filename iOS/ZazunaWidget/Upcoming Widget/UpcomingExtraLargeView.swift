//
//  UpcomingExtraLargeView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct UpcomingExtraLargeView: View {
    let vm: UpcomingWidgetViewModel
    let calendar: CalendarWidgetViewModel
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension UpcomingExtraLargeView {
    private var content: some View {
        HStack(spacing: Metrics.widgetInset) {
            UpcomingLargeView(vm: vm)
            CalendarMonthView(vm: calendar, showsAmount: false)
                .dynamicTypeSize(...DynamicTypeSize.large)
        }
        .padding(Metrics.widgetInset)
    }
}
