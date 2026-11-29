//
//  FormTitles.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct FormTitles {
    var close: String {
        L10n("Settings.close")
    }
    
    var save: String {
        L10n("PaymentForm.save")
    }
    
    var done: String {
        L10n("Payments.Action.done")
    }
    
    var cancel: String {
        L10n("Payments.Action.cancel")
    }
    
    var discard: String {
        L10n("PaymentForm.discard")
    }
    
    var discardMessage: String {
        L10n("PaymentForm.discard.message")
    }
    
    var name: String {
        L10n("PaymentForm.name")
    }
    
    var amount: String {
        L10n("Spends.amount")
    }
    
    var currency: String {
        L10n("Currency.title")
    }
    
    var category: String {
        L10n("PaymentDetail.category")
    }
    
    var date: String {
        L10n("Spends.date")
    }
    
    var cycle: String {
        L10n("PaymentForm.cycle")
    }
    
    var note: String {
        L10n("Spends.note")
    }
    
    func categoryEdit(isEmpty: Bool) -> String {
        isEmpty ? L10n("Payments.Action.add") : L10n("Payments.Menu.edit")
    }
    
    func categoryEditLabel(isEmpty: Bool) -> String {
        isEmpty ? L10n("Categories.Editor.add") : L10n("Categories.edit")
    }
}
