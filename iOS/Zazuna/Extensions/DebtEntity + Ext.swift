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
        
        let side = DebtKind(rawValue: kind ?? "") ?? .borrowed
        
        return Debt(
            id: id,
            name: name,
            kind: side,
            category: .fitting(DebtCategory(rawValue: category ?? "") ?? .other, for: side),
            amount: amount as Decimal? ?? 0,
            currencyCode: currencyCode,
            dueDate: dueDate.flatMap { Calendar.zazuna.date(fromDay: $0) },
            note: note ?? "",
            createdAt: createdAt ?? .now
        )
    }
    
    func update(from debt: Debt) {
        id = debt.id
        name = debt.name
        kind = debt.kind.rawValue
        category = debt.category.rawValue
        amount = debt.amount as NSDecimalNumber
        currencyCode = debt.currencyCode
        dueDate = debt.dueDate.map { Calendar.zazuna.dayString(from: $0) }
        note = debt.note
        createdAt = debt.createdAt
    }
}
