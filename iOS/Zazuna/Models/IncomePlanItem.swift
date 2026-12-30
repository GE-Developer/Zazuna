//
//  IncomePlanItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct IncomePlanItem: Identifiable, Hashable {
    var id: UUID {
        plan.id
    }
    
    let plan: IncomePlan
    let category: PaymentCategory?
    let color: ShareColor
    let amount: MoneyStrings
    let cycleText: String
    let dueText: String
}
