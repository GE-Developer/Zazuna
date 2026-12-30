//
//  ImportDraft.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ImportDraft: Identifiable, Sendable, Equatable {
    enum Exclusion: Sendable, Equatable {
        case inApp(String?)
        case ownTransfer
        case pending
        case refunded
        case cash
        case duplicate
        case ended
    }
    
    var spend: Spend?
    var payment: Payment?
    var exclusion: Exclusion?
    var isIncluded: Bool
    var marks: Set<AIField>
    var kind: String
    
    var isIncome: Bool {
        spend?.kind == .income
    }
    
    let id: UUID
    let file: Int
    
    init(id: UUID, file: Int, spend: Spend? = nil, payment: Payment? = nil, exclusion: Exclusion? = nil, isIncluded: Bool, marks: Set<AIField>, kind: String = "") {
        self.id = id
        self.file = file
        self.spend = spend
        self.payment = payment
        self.exclusion = exclusion
        self.isIncluded = isIncluded
        self.marks = marks
        self.kind = kind
    }
}
