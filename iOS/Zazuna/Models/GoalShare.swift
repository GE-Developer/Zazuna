//
//  GoalShare.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct GoalShare: Identifiable, Hashable {
    var id: UUID { goalID }
    
    let goalID: UUID
    let amount: Decimal
}
