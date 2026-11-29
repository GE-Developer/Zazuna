//
//  ExpectedItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ExpectedItem: Identifiable, Hashable {
    let expectation: ExpectedIncome
    let title: String
    let subtitle: String
    let isOverdue: Bool
    let amount: MoneyStrings
    let categoryTitle: String
    let accessibilityLabel: String
    let markLabel: String
    
    var id: String {
        expectation.id
    }
}
