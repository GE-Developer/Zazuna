//
//  KindCode.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum KindCode: String, Codable, Sendable {
    case oneTime = "one_time"
    case subscription
    case bill
    case income
    
    var kind: CategoryKind {
        switch self {
        case .oneTime: .spending
        case .subscription: .subscription
        case .bill: .expense
        case .income: .income
        }
    }
    
    var word: String {
        switch self {
        case .oneTime: "one-time"
        case .subscription: "subscriptions"
        case .bill: "bills"
        case .income: "income"
        }
    }
    
    init(_ kind: CategoryKind) {
        switch kind {
        case .spending: self = .oneTime
        case .subscription: self = .subscription
        case .expense: self = .bill
        case .income: self = .income
        }
    }
    
    init(_ kind: PaymentKind) {
        self.init(CategoryKind(kind))
    }
}
