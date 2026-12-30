//
//  ExpectedItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ExpectedItem: Identifiable, Hashable {
    var id: String {
        expectation.id
    }
    
    let expectation: ExpectedIncome
    let title: String
    let subtitle: String
    let isOverdue: Bool
    let amount: MoneyStrings
    let categoryTitle: String
    let accessibilityLabel: String
    let markLabel: String
}
