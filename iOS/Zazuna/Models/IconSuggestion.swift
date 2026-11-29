//
//  IconSuggestion.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct IconSuggestion: Identifiable, Hashable {
    let name: String
    let icon: PaymentIcon
    
    var id: PaymentIcon { icon }
}
