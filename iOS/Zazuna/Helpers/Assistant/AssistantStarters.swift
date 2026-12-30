//
//  AssistantStarters.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum AssistantStarters {
    private static let slotCount = 4
    private static let dueDays = 7
    
    static func specs(snapshot: AssistantSnapshot, entry: AssistantEntry?) -> [StarterSpec] {
        guard hasRecords(snapshot) else { return [.example(.lunch), .example(.salary)] }
        
        let calendar = snapshot.calendar
        let month = calendar.monthStart(of: snapshot.today)
        let previous = calendar.date(byAdding: .month, value: -1, to: month) ?? month
        let top = topCategory(since: month, snapshot: snapshot).flatMap { $0 == entry?.categoryID ? nil : $0 }
        var slots: [StarterSpec] = []
        if let entry, entry.month != nil || entry.categoryID != nil {
            slots.append(.context(entry))
        }
        if hasRecords(from: previous, to: month, snapshot: snapshot) {
            slots.append(.review(month: calendar.monthString(from: previous)))
        }
        if let top {
            slots.append(.categoryThisMonth(top))
        }
        if !snapshot.assets.isEmpty {
            slots.append(.assets)
        }
        if hasDues(snapshot) {
            slots.append(.due)
        }
        if !snapshot.debts.isEmpty {
            slots.append(.debts)
        }
        if !snapshot.goals.isEmpty {
            slots.append(.goals)
        }
        return Array(slots.prefix(slotCount))
    }
    
    private static func hasRecords(_ snapshot: AssistantSnapshot) -> Bool {
        !snapshot.spends.isEmpty || !snapshot.incomes.isEmpty || !snapshot.payments.isEmpty || !snapshot.plans.isEmpty
            || !snapshot.goals.isEmpty || !snapshot.debts.isEmpty || !snapshot.assets.isEmpty
    }
    
    private static func hasRecords(from start: Date, to end: Date, snapshot: AssistantSnapshot) -> Bool {
        let recurrence = RecurrenceCalculator(calendar: snapshot.calendar)
        let isInside: (Spend) -> Bool = { $0.day >= start && $0.day < end }
        return snapshot.spends.contains { isInside($0) } || snapshot.incomes.contains { isInside($0) }
            || snapshot.payments.contains { !recurrence.dueDates(for: $0, from: start, until: end).isEmpty }
    }
    
    private static func hasDues(_ snapshot: AssistantSnapshot) -> Bool {
        let calendar = snapshot.calendar
        let recurrence = RecurrenceCalculator(calendar: calendar)
        let today = calendar.startOfDay(for: snapshot.today)
        let end = calendar.date(byAdding: .day, value: dueDays + 1, to: today) ?? today
        return snapshot.payments.contains { !$0.isArchived && !recurrence.dueDates(for: $0, from: today, until: end).isEmpty }
            || snapshot.plans.contains { !$0.isArchived && !recurrence.dueDates(for: $0, from: today, until: end).isEmpty }
    }
    
    private static func topCategory(since month: Date, snapshot: AssistantSnapshot) -> UUID? {
        let calculator = SpendCalculator()
        let baseCode = snapshot.currency.baseCode
        let convert = snapshot.currency.conversion
        let totals = snapshot.spends.filter { $0.day >= month }.reduce(into: [UUID: Decimal]()) { totals, spend in
            guard let id = spend.categoryID else { return }
            totals[id, default: 0] += calculator.baseAmount(of: spend, baseCode: baseCode, convert: convert) ?? 0
        }
        let top = snapshot.categories.filter { $0.kind == .spending }.max { (totals[$0.id] ?? 0) < (totals[$1.id] ?? 0) }
        return top.flatMap { (totals[$0.id] ?? 0) > 0 ? $0.id : nil }
    }
}
