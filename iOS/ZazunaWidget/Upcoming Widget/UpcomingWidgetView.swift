//
//  UpcomingWidgetView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import WidgetKit

struct UpcomingWidgetView: View {
    @Environment(\.widgetFamily) private var family
    
    let entry: WidgetEntry
    
    var body: some View {
        content
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}

// MARK: - Builder
extension UpcomingWidgetView {
    @ViewBuilder
    private var content: some View {
        switch entry.content {
        case .locked: WidgetMessageView(kind: .locked, date: entry.date)
        case .empty: WidgetMessageView(kind: .empty, date: entry.date)
        case .schedule(let schedule): payments(schedule)
        }
    }
    
    @ViewBuilder
    private func payments(_ schedule: WidgetSchedule) -> some View {
        let vm = UpcomingWidgetViewModel(schedule: schedule)
        
        if let next = vm.next {
            widget(vm, next: next, schedule: schedule)
                .widgetLight(glow(for: next), at: entry.date)
        } else {
            WidgetMessageView(kind: .empty, date: entry.date)
        }
    }
    
    @ViewBuilder
    private func widget(_ vm: UpcomingWidgetViewModel, next: DueItem, schedule: WidgetSchedule) -> some View {
        switch family {
        case .accessoryCircular: UpcomingCircularView(item: next)
        case .accessoryRectangular: UpcomingRectangularView(item: next)
        case .accessoryInline: UpcomingInlineView(item: next)
        case .systemMedium: UpcomingMediumView(vm: vm)
        case .systemLarge: UpcomingLargeView(vm: vm).padding(Metrics.widgetInset)
        case .systemExtraLarge: extraLarge(vm, schedule: schedule)
        default: UpcomingSmallView(item: next)
        }
    }
    
    private func extraLarge(_ vm: UpcomingWidgetViewModel, schedule: WidgetSchedule) -> some View {
        UpcomingExtraLargeView(vm: vm, calendar: CalendarWidgetViewModel(schedule: schedule))
    }
}

// MARK: - Logic
extension UpcomingWidgetView {
    private func glow(for next: DueItem) -> [Color] {
        family == .systemSmall ? Color.zazuna.glow(next.due.colorHex) : Color.zazuna.glow
    }
}
