//
//  AssetEntity + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

extension AssetEntity {
    var asset: Asset? {
        guard let id, let name, let currencyCode else { return nil }
        
        return Asset(
            id: id,
            name: name,
            amount: amount as Decimal? ?? 0,
            currencyCode: currencyCode,
            category: AssetCategory(rawValue: category ?? "") ?? .other,
            customIcon: AssetIcon(rawValue: icon ?? ""),
            note: note ?? "",
            createdAt: createdAt ?? .now
        )
    }
    
    func update(from asset: Asset) {
        id = asset.id
        name = asset.name
        amount = asset.amount as NSDecimalNumber
        currencyCode = asset.currencyCode
        category = asset.category.rawValue
        icon = asset.customIcon?.rawValue
        note = asset.note
        createdAt = asset.createdAt
    }
}
