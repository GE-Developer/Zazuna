//
//  BalanceChoice.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum BalanceChoice: Hashable {
    case unanswered
    case off
    case on
    
    var isAnswered: Bool {
        self != .unanswered
    }
    
    init(stored: Bool?) {
        self = stored.map { $0 ? .on : .off } ?? .unanswered
    }
}
