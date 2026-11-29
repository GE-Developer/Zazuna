//
//  GoalSplitPart.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct GoalSplitPart: Identifiable {
    let goalID: UUID
    var amount: AmountInput
    var autoText: String?
    
    nonisolated var id: UUID { goalID }
    
    var isAuto: Bool {
        autoText == amount.text
    }
}
