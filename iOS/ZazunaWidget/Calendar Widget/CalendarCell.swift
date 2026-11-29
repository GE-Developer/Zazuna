//
//  CalendarCell.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import WidgetKit

struct CalendarCell: View {
    let day: CalendarDay?
    
    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Builder
extension CalendarCell {
    @ViewBuilder
    private var content: some View {
        if let day {
            cell(day)
                .opacity(day.isPast ? 0.45 : 1)
                .accessibilityElement(children: .combine)
        } else {
            Color.zazuna.clear
        }
    }
    
    private func cell(_ day: CalendarDay) -> some View {
        VStack(spacing: 1) {
            CalendarNumber(day: day, size: 17, font: .caption2)
            
            if let due = day.dues.first {
                DueMark(due: due, moreCount: day.dues.count - 1, size: 15)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { fill(day) }
    }
    
    @ViewBuilder
    private func fill(_ day: CalendarDay) -> some View {
        if let due = day.dues.first {
            Color.zazuna.customGlyph(due.colorHex)
                .opacity(0.16)
                .clipShape(.rect(cornerRadius: 9, style: .continuous))
        }
    }
}
