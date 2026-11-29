//
//  CalendarHeader.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import WidgetKit

struct CalendarHeader: View {
    let title: String
    let shortTitle: String
    var amount: MoneyStrings?
    var note: String?
    var shortNote: String?
    
    var body: some View {
        content
            .foregroundStyle(Color.zazuna.mainText)
            .padding(.horizontal, Metrics.widgetTextInset)
            .padding(.top, Metrics.widgetTextInset)
            .accessibilityElement(children: .combine)
    }
}

// MARK: - Builder
extension CalendarHeader {
    private var content: some View {
        TitleValueLayout(valueShare: Metrics.moneyShare) {
            FittingText(text: title, shortText: shortTitle)
                .font(.headline)
                .widgetAccentable()
            
            VStack(alignment: .trailing, spacing: 0) {
                if let note {
                    FittingText(text: note, shortText: shortNote ?? note)
                        .font(.caption2.weight(.medium))
                }
                
                if let amount {
                    MoneyLabel(money: amount)
                        .font(.headline)
                        .fontDesign(.rounded)
                        .privacySensitive()
                }
            }
        }
    }
}
