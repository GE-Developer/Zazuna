//
//  DueItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct DueItem: Identifiable {
    var id: String { due.id }
    
    var url: URL? {
        DeepLink.payment(due.paymentID).url
    }
    
    let due: PaymentDue
    let amount: MoneyStrings
    let dueText: String
    let dueShortText: String
    let dayNumber: String
    let monthName: String
    let shortDate: String
    
    let moreCount: Int
}
