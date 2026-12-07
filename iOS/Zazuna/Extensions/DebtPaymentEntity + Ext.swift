//
//  DebtPaymentEntity + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

extension DebtPaymentEntity {
    var payment: DebtPayment? {
        guard
            let id,
            let debtID = debt?.id,
            let currencyCode = currencyCode ?? debt?.currencyCode,
            let day = Calendar.zazuna.date(fromDay: day ?? "")
        else { return nil }
        
        return DebtPayment(
            id: id,
            debtID: debtID,
            amount: amount as Decimal? ?? 0,
            currencyCode: currencyCode,
            day: day,
            note: note ?? "",
            createdAt: createdAt ?? day
        )
    }
    
    func update(from payment: DebtPayment, debt: DebtEntity) {
        id = payment.id
        amount = payment.amount as NSDecimalNumber
        currencyCode = payment.currencyCode
        day = Calendar.zazuna.dayString(from: payment.day)
        note = payment.note
        createdAt = payment.createdAt
        self.debt = debt
    }
}
