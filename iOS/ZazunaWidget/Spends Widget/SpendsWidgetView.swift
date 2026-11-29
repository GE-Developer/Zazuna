//
//  SpendsWidgetView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import WidgetKit

struct SpendsWidgetView: View {
    @Environment(\.widgetFamily) private var family
    
    let entry: WidgetEntry
    
    var body: some View {
        content
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}

// MARK: - Builder
extension SpendsWidgetView {
    @ViewBuilder
    private var content: some View {
        switch entry.content {
        case .locked: WidgetMessageView(kind: .locked, date: entry.date)
        case .empty: spends(WidgetSchedule(today: entry.date, baseCode: fallbackCode, dues: []))
        case .schedule(let schedule): spends(schedule)
        }
    }
    
    private func spends(_ schedule: WidgetSchedule) -> some View {
        widget(SpendsWidgetViewModel(schedule: schedule))
            .widgetLight(Color.zazuna.glow, at: entry.date)
    }
    
    @ViewBuilder
    private func widget(_ vm: SpendsWidgetViewModel) -> some View {
        switch family {
        case .accessoryRectangular: SpendsRectangularView(vm: vm)
        case .accessoryInline: SpendsInlineView(vm: vm)
        case .systemMedium: SpendsMediumView(vm: vm)
        default: SpendsSmallView(vm: vm)
        }
    }
}

// MARK: - Logic
extension SpendsWidgetView {
    private var fallbackCode: String {
        Locale.current.currency?.identifier ?? "USD"
    }
}
