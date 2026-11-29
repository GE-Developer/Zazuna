//
//  CalendarWidgetView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import WidgetKit

struct CalendarWidgetView: View {
    @Environment(\.widgetFamily) private var family
    
    let entry: WidgetEntry
    
    var body: some View {
        content
            .dynamicTypeSize(...DynamicTypeSize.large)
    }
}

// MARK: - Builder
extension CalendarWidgetView {
    @ViewBuilder
    private var content: some View {
        switch entry.content {
        case .locked: WidgetMessageView(kind: .locked, date: entry.date)
        case .empty: WidgetMessageView(kind: .empty, date: entry.date)
        case .schedule(let schedule): calendar(CalendarWidgetViewModel(schedule: schedule))
        }
    }
    
    private func calendar(_ vm: CalendarWidgetViewModel) -> some View {
        ZStack {
            if family == .systemLarge {
                CalendarMonthView(vm: vm)
            } else {
                CalendarWeekView(vm: vm)
            }
        }
        .padding(Metrics.widgetInset)
        .widgetLight(Color.zazuna.glow, at: entry.date)
        .widgetURL(vm.paymentsURL)
    }
}
