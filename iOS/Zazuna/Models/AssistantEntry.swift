//
//  AssistantEntry.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct AssistantEntry: Hashable, Identifiable, Sendable {
    var id: Self { self }
    
    let month: Date?
    let categoryID: UUID?
    let side: CashflowSide
}
