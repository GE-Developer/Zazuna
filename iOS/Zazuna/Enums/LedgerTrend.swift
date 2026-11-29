//
//  LedgerTrend.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum LedgerTrend: Equatable {
    case yield(net: Decimal, ratio: Double, excludedCount: Int)
    case ownership(monthly: Decimal, excludedCount: Int)
    
    var excludedCount: Int {
        switch self {
        case .yield(_, _, let count), .ownership(_, let count): count
        }
    }
}
