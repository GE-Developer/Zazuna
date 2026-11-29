//
//  IncomePlanRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct IncomePlanRow: View {
    let item: IncomePlanItem
    
    var body: some View {
        content
            .accessibilityElement(children: .combine)
    }
}

// MARK: - Builder
extension IncomePlanRow {
    private var content: some View {
        ListRow(height: .avatar, valueShare: Metrics.moneyShare) {
            TintedIcon(image: Image.system.category(item.category), color: item.color)
        } title: {
            RowTitles(title: item.plan.name, subtitle: item.dueText)
        } value: {
            RowValue(money: item.amount, subtitle: item.cycleText)
        }
    }
}
