//
//  CalendarMonthView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct CalendarMonthView: View {
    let vm: CalendarWidgetViewModel
    var showsAmount = true
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension CalendarMonthView {
    private var content: some View {
        VStack(spacing: Metrics.spaceS) {
            CalendarHeader(
                title: vm.monthTitle,
                shortTitle: vm.monthShortTitle,
                amount: showsAmount ? vm.monthAmount : nil,
                note: showsAmount ? vm.monthNote : nil,
                shortNote: vm.monthShortNote
            )
            
            VStack(spacing: 3) {
                weekdays
                
                ForEach(vm.weeks.indices, id: \.self) { index in
                    week(vm.weeks[index])
                }
            }
            .widgetCard(padding: Metrics.widgetCardPadding)
        }
    }
    
    private var weekdays: some View {
        HStack(spacing: 3) {
            ForEach(vm.weekdays, id: \.self) { weekday in
                Text(weekday)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(Color.zazuna.secondaryText)
                    .fitsOneLine()
                    .frame(maxWidth: .infinity)
            }
        }
        .accessibilityHidden(true)
    }
    
    private func week(_ days: [CalendarDay?]) -> some View {
        HStack(spacing: 3) {
            ForEach(days.indices, id: \.self) { index in
                CalendarCell(day: days[index])
            }
        }
    }
}
