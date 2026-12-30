//
//  Outlook.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct Outlook: Equatable {
    struct Flow: Equatable {
        let itemID: UUID
        let name: String
        let date: Date
        let amount: Decimal?
        let currencyCode: String
        let baseAmount: Decimal?
    }
    
    struct Pace: Equatable {
        let perDay: Decimal
        let excludedCount: Int
        let large: [Spend]
    }
    
    struct Path: Equatable {
        let lowest: Decimal
        let lowestDay: Date
        let end: Decimal
    }
    
    struct Verdict: Equatable {
        let lowest: Decimal
        let shortBy: Decimal?
        let fit: OutlookFit
    }
    
    struct Forecast: Equatable {
        let plain: Path
        let usual: Path?
        let freePerDay: Decimal
        let verdict: Verdict
    }
    
    let until: Date
    let days: Int
    let payments: [Flow]
    let incomes: [Flow]
    let unmarked: [Flow]
    let pace: Pace?
    let forecast: Forecast?
}
