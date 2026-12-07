//
//  DebtEntity + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

extension DebtEntity {
    var debt: Debt? {
        guard let id, let name, let currencyCode else { return nil }
        
        return Debt(
            id: id,
            name: name,
            category: DebtCategory(rawValue: category ?? "") ?? .other,
            amount: amount as Decimal? ?? 0,
            currencyCode: currencyCode,
            dueDate: dueDate.flatMap(Calendar.zazuna.date(fromDay:)),
            note: note ?? "",
            createdAt: createdAt ?? .now
        )
    }
    
    func update(from debt: Debt) {
        id = debt.id
        name = debt.name
        category = debt.category.rawValue
        amount = debt.amount as NSDecimalNumber
        currencyCode = debt.currencyCode
        dueDate = debt.dueDate.map(Calendar.zazuna.dayString(from:))
        note = debt.note
        createdAt = debt.createdAt
    }
}
