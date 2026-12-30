//
//  CommonTitles.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct CommonTitles {
    var add: String {
        L10n("Payments.Action.add")
    }
    
    var cancel: String {
        L10n("Payments.Action.cancel")
    }
    
    var close: String {
        L10n("Settings.close")
    }
    
    var delete: String {
        L10n("Payments.Action.delete")
    }
    
    var done: String {
        L10n("Payments.Action.done")
    }
    
    var edit: String {
        L10n("Payments.Menu.edit")
    }
    
    var menu: String {
        L10n("Payments.Menu.title")
    }
    
    var ok: String {
        L10n("Payments.Action.ok")
    }
    
    var retry: String {
        L10n("Paywall.retry")
    }
    
    var save: String {
        L10n("PaymentForm.save")
    }
    
    var settings: String {
        L10n("Settings.title")
    }
    
    var segment: String {
        L10n("Segment.title")
    }
    
    var search: String {
        L10n("Payments.Search.prompt")
    }
    
    var noResults: String {
        L10n("Catalog.Empty.title")
    }
    
    var name: String {
        L10n("PaymentForm.name")
    }
    
    var amount: String {
        L10n("Spends.amount")
    }
    
    var minus: String {
        L10n("Amount.minus")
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
    
    var icon: String {
        L10n("PaymentForm.icon")
    }
    
    var converted: String {
        L10n("Detail.converted")
    }
    
    var month: String {
        L10n("Spends.month")
    }
    
    var setAside: String {
        L10n("Goals.split")
    }
    
    var repeatToday: String {
        L10n("Spends.repeat")
    }
    
    func categoryEdit(isEmpty: Bool) -> String {
        isEmpty ? add : edit
    }
    
    func categoryEditLabel(isEmpty: Bool) -> String {
        isEmpty ? L10n("Categories.Editor.add") : L10n("Categories.edit")
    }
}
