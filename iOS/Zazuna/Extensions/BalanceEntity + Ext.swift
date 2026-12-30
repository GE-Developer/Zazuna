//
//  BalanceEntity + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

extension BalanceEntity {
    var record: BalanceRecord? {
        guard
            let id,
            let currencyCode,
            let day = Calendar.zazuna.date(fromDay: day ?? "")
        else { return nil }
        
        return BalanceRecord(
            id: id,
            amount: amount as Decimal? ?? 0,
            currencyCode: currencyCode,
            day: day,
            createdAt: createdAt ?? day
        )
    }
    
    var shift: BalanceShift? {
        guard let deletedItem, let record else { return nil }
        return BalanceShift(item: deletedItem, record: record)
    }
    
    func update(from record: BalanceRecord) {
        id = record.id
        amount = record.amount as NSDecimalNumber
        currencyCode = record.currencyCode
        
        if day == nil {
            day = Calendar.zazuna.dayString(from: record.day)
            createdAt = record.createdAt
        }
    }
    
    func update(from shift: BalanceShift) {
        update(from: shift.record)
        deletedItem = shift.item
    }
}
