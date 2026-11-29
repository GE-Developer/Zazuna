//
//  GoalShare.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct GoalShare: Identifiable, Hashable {
    let goalID: UUID
    var amount: Decimal
    
    var id: UUID { goalID }
}
