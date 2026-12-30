//
//  AIMarkHints.swift
//  Zazuna
//
//  Created by GE-Developer
//

@MainActor
struct AIMarkHints {
    var amount: String? {
        switch (marks.contains(.amount), marks.contains(.currency)) {
        case (true, true): L10n("AI.check.amountCurrency")
        case (true, false): L10n("AI.check.amount")
        case (false, true): L10n("AI.check.currency")
        case (false, false): nil
        }
    }
    
    var name: String? {
        marks.contains(.note) ? L10n("AI.check.name") : nil
    }
    
    var note: String? {
        marks.contains(.note) ? L10n("AI.check.note") : nil
    }
    
    var category: String? {
        marks.contains(.category) ? L10n("AI.check.category") : nil
    }
    
    var date: String? {
        marks.contains(.date) ? L10n("AI.check.date") : nil
    }
    
    var schedule: String? {
        switch (marks.contains(.date), marks.contains(.cycle)) {
        case (true, true): L10n("AI.check.schedule")
        case (true, false): L10n("AI.check.date")
        case (false, true): L10n("AI.check.cycle")
        case (false, false): nil
        }
    }
    
    var debt: String? {
        marks.contains(.debt) ? L10n("AI.check.debt") : nil
    }
    
    var debtKind: String? {
        marks.contains(.debtKind) ? L10n("AI.check.debtKind") : nil
    }
    
    let marks: Set<AIField>
}
