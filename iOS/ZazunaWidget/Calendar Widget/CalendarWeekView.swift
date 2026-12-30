//
//  CalendarWeekView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct CalendarWeekView: View {
    let vm: CalendarWidgetViewModel
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension CalendarWeekView {
    private var content: some View {
        VStack(spacing: Metrics.spaceS) {
            CalendarHeader(title: vm.weekTitle, shortTitle: vm.weekShortTitle, amount: vm.weekAmount, note: vm.weekNote, shortNote: vm.weekShortNote)
            
            HStack(spacing: Metrics.spaceXS) {
                ForEach(vm.week) { column($0) }
            }
            .widgetCard(padding: Metrics.widgetCardPadding)
        }
    }
    
    private func column(_ day: CalendarDay) -> some View {
        CalendarColumn(day: day, weekday: vm.weekday(of: day))
    }
}
