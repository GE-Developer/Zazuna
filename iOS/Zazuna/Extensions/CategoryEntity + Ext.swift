//
//  CategoryEntity + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

extension CategoryEntity {
    var paymentCategory: PaymentCategory? {
        guard let id else { return nil }
        
        let preset = DefaultCategory(rawValue: preset ?? "")
        
        return PaymentCategory(
            id: id,
            customName: customName,
            preset: preset,
            kind: preset?.kind ?? CategoryKind(rawValue: kind ?? "") ?? .subscription,
            sortOrder: Int(sortOrder),
            colorSlot: preset == nil ? colorSlot?.intValue : nil
        )
    }
    
    func update(from category: PaymentCategory) {
        id = category.id
        customName = category.customName
        preset = category.preset?.rawValue
        kind = category.kind.rawValue
        sortOrder = Int32(category.sortOrder)
        colorSlot = category.preset == nil ? category.colorSlot.map { NSNumber(value: $0) } : nil
    }
}
