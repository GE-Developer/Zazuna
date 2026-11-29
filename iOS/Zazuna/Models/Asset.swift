//
//  Asset.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct Asset: Identifiable, Hashable {
    var id = UUID()
    var name = ""
    var amount: Decimal = 0
    var currencyCode: String
    var category = AssetCategory.realEstate
    var customIcon: AssetIcon?
    var note = ""
    var createdAt = Date.now
    
    var icon: AssetIcon {
        get { customIcon ?? category.icon }
        set { customIcon = newValue == category.icon ? nil : newValue }
    }

}
