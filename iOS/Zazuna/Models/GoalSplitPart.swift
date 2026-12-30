//
//  GoalSplitPart.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct GoalSplitPart: Identifiable {
    var amount: AmountInput
    var autoText: String?
    
    nonisolated var id: UUID { goalID }
    
    var isAuto: Bool {
        autoText == amount.text
    }
    
    let goalID: UUID
    
    init(goalID: UUID, amount: AmountInput, autoText: String? = nil) {
        self.goalID = goalID
        self.amount = amount
        self.autoText = autoText
    }
}
