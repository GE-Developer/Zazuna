//
//  PaymentEditor.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct PaymentEditor {
    private let mover = DueDayMover()
    
    func edited(_ draft: Payment, amount: Decimal?, from initial: Payment) -> Payment {
        var edited = draft
        edited.name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        edited.purpose = draft.purpose.trimmingCharacters(in: .whitespacesAndNewlines)
        edited.website = draft.website.trimmingCharacters(in: .whitespacesAndNewlines)
        edited.amount = amount
        
        if edited.currencyCode != initial.currencyCode {
            edited.pastPrices = []
            edited.paidAmounts = [:]
        } else if edited.firstBillDate != initial.firstBillDate || edited.cycle != initial.cycle {
            edited.paidAmounts = mover.moved(edited.paidAmounts, in: edited)
        }
        
        edited.lastBillDate = draft.lastBillDate.map { max($0, draft.firstBillDate) }
        return edited
    }
    
    func priced(_ edited: Payment, keepingOldPrice: Bool, from initial: Payment, today: Date) -> Payment {
        var edited = edited
        
        if keepingOldPrice {
            edited.rememberPrice(initial.amount, until: today)
        } else {
            edited.pastPrices = []
        }
        
        return edited
    }
}
