//
//  DetailSummary.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct DetailSummary<Extra: View>: View {
    let money: MoneyStrings
    let subtitle: String
    var trailing: String?
    var trailingSubtitle = ""
    
    @ViewBuilder let extra: Extra
    
    var body: some View {
        content
            .listRowBackground(Color.zazuna.groupBackground)
    }
}

// MARK: - Builder
extension DetailSummary {
    private var content: some View {
        Section {
            AdaptiveStack(alignment: .top) {
                SummaryItem(money: money, subtitle: subtitle)
            } trailing: {
                if let trailing {
                    SummaryItem(title: trailing, subtitle: trailingSubtitle, alignment: .trailing)
                        .layoutPriority(1)
                }
            }
            .rowHeight(.lines)
            
            extra
        }
    }
}
