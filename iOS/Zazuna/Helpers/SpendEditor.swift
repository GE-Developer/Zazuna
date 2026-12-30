//
//  SpendEditor.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct SpendEditor {
    func edited(_ draft: Spend, amount: Decimal?, from initial: Spend, snapshot: (Spend) -> Spend) -> Spend {
        var edited = draft
        edited.note = draft.note.trimmingCharacters(in: .whitespacesAndNewlines)
        edited.amount = amount ?? 0
        edited.day = Calendar.zazuna.startOfDay(for: draft.day)
        
        let isRepriced = edited.amount != initial.amount
            || edited.currencyCode != initial.currencyCode
            || edited.baseCode == nil
        
        return isRepriced ? snapshot(edited) : edited
    }
    
    func repeated(_ spend: Spend, now: Date, id: UUID = UUID()) -> Spend {
        var copy = spend
        copy.id = id
        copy.day = Calendar.zazuna.startOfDay(for: now)
        copy.planID = nil
        copy.planDay = nil
        copy.keptPlanDay = nil
        copy.createdAt = now
        copy.importDay = nil
        return copy
    }
}
