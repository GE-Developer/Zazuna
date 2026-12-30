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
        }
        
        if let carried = paidAmounts(edited.paidAmounts, after: initial, becomes: edited) {
            edited.paidAmounts = carried
        }
        
        edited.lastBillDate = draft.lastBillDate.map { max($0, draft.firstBillDate) }
        return edited
    }
    
    func paidAmounts(_ amounts: [String: Decimal], after old: Payment, becomes new: Payment) -> [String: Decimal]? {
        if new.currencyCode != old.currencyCode {
            return [:]
        }
        
        if new.firstBillDate != old.firstBillDate || new.cycle != old.cycle {
            return mover.moved(amounts, in: new, notAfter: new.cycle == old.cycle ? nil : AppDependencies.now)
        }
        
        return nil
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
    
    func needsCurrencyQuestion(_ edited: Payment, initial: Payment, hasPastPayments: Bool) -> Bool {
        edited.currencyCode != initial.currencyCode && hasPastPayments
    }
    
    func needsPriceQuestion(_ edited: Payment, initial: Payment, hasPastPayments: Bool) -> Bool {
        guard edited.amount != initial.amount, edited.currencyCode == initial.currencyCode else { return false }
        return hasPastPayments
    }
}
