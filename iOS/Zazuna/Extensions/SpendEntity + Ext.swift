//
//  SpendEntity + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

extension SpendEntity {
    var spend: Spend? {
        guard
            let id,
            let currencyCode,
            let day = Calendar.zazuna.date(fromDay: day ?? "")
        else { return nil }
        
        let planID = plan?.id
        
        return Spend(
            id: id,
            kind: JournalKind(rawValue: kind ?? "") ?? .spending,
            amount: amount as Decimal? ?? 0,
            currencyCode: currencyCode,
            baseAmount: baseAmount as Decimal?,
            baseCode: baseCode,
            day: day,
            categoryID: category?.id,
            note: note ?? "",
            planID: planID,
            planDay: planID == nil ? nil : planDay,
            planAmount: planID == nil ? nil : planAmount as Decimal?,
            createdAt: createdAt ?? day
        )
    }
    
    func update(from spend: Spend, category: CategoryEntity?, plan: IncomePlanEntity?) {
        id = spend.id
        kind = spend.kind.rawValue
        amount = spend.amount as NSDecimalNumber
        currencyCode = spend.currencyCode
        baseAmount = spend.baseAmount.map { $0 as NSDecimalNumber }
        baseCode = spend.baseCode
        day = Calendar.zazuna.dayString(from: spend.day)
        note = spend.note
        createdAt = spend.createdAt
        planDay = plan == nil ? nil : spend.planDay
        planAmount = plan == nil ? nil : spend.planAmount.map { $0 as NSDecimalNumber }
        self.category = category
        self.plan = plan
    }
}
