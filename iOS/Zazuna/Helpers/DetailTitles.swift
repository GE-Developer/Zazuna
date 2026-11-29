//
//  DetailTitles.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct DetailTitles {
    var menu: String {
        L10n("Payments.Menu.title")
    }
    
    var edit: String {
        L10n("Payments.Menu.edit")
    }
    
    var converted: String {
        L10n("Detail.converted")
    }
    
    var category: String {
        L10n("PaymentDetail.category")
    }
    
    var currency: String {
        L10n("Currency.title")
    }
}
