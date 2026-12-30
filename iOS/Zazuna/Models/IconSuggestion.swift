//
//  IconSuggestion.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct IconSuggestion: Identifiable, Hashable {
    var id: PaymentIcon { icon }
    
    var bundleID: String?
    
    let name: String
    let icon: PaymentIcon
}
