//
//  AssistantJournalWindow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum AssistantJournalWindow {
    static func need(for ops: [AssistantOp], maps: ContextMaps, today: Date, calendar: Calendar) -> JournalNeed {
        let needs = ops.map { need(of: $0, maps: maps, today: today, calendar: calendar) }
        guard !needs.contains(.all) else { return .all }
        
        let days = needs.compactMap { need -> String? in
            guard case .since(let day) = need else { return nil }
            return day
        }
        return days.min().map { .since($0) } ?? .none
    }
    
    private static func need(of op: AssistantOp, maps: ContextMaps, today: Date, calendar: Calendar) -> JournalNeed {
        switch op.kind {
        case .search:
            return searchNeed(of: op, maps: maps, today: today, calendar: calendar)
        case .review:
            return .all
        case .show where op.showType == .signals:
            return .since(calendar.dayString(from: SignalFinder.start(today: today, calendar: calendar)))
        case .show:
            let readsJournal = [.plans, .expected, .upcoming, .outlook].contains(op.showType) || op.span == .sinceIncome
            return readsJournal ? .all : .none
        case .add:
            return op.replace ? .all : draftNeed(of: op.records, today: today, calendar: calendar)
        case .act where op.action == .markPaid && !op.amount.isEmpty:
            return draftNeed(of: [DraftFields(date: op.date)], today: today, calendar: calendar)
        case .edit, .act, .delete, .open:
            let readsReceipts = op.kind == .act ? [.receive, .skip, .unskip].contains(op.action) : AssistantSelector.targetsDays(of: op, type: .regularIncome)
            if op.targetType == .regularIncome, readsReceipts {
                return .all
            }
            return selectorNeed(of: op, calendar: calendar)
        }
    }
    
    private static func searchNeed(of op: AssistantOp, maps: ContextMaps, today: Date, calendar: Calendar) -> JournalNeed {
        guard op.span != .sinceIncome || !op.from.isEmpty || !op.to.isEmpty else { return .all }
        
        let query = SearchTool.query(of: op, maps: maps, today: today, calendar: calendar)
        let earliest = SearchTool.totalMonth(of: query, today: today, calendar: calendar).flatMap { month in
            calendar.date(byAdding: .month, value: -UsualSpending.monthCount, to: month)
        }
        let start = earliest ?? SearchEngine(calendar: calendar, today: today).window(of: query).start
        return .since(calendar.dayString(from: start))
    }
    
    private static func draftNeed(of records: [DraftFields], today: Date, calendar: Calendar) -> JournalNeed {
        let parser = AIValueParser(calendar: calendar)
        let start = calendar.startOfDay(for: today)
        let days = records
            .filter { [.spend, .income, .repayment].contains($0.type) }
            .map { min(parser.day(from: $0.date) ?? start, start) }
        guard let earliest = days.min() else { return .none }
        
        let since = calendar.date(byAdding: .day, value: -1, to: earliest) ?? earliest
        return .since(calendar.dayString(from: since))
    }
    
    private static func selectorNeed(of op: AssistantOp, calendar: Calendar) -> JournalNeed {
        guard op.targetType == .spend || op.targetType == .income else { return .none }
        guard op.pick == .none else { return .all }
        
        let parser = AIValueParser(calendar: calendar)
        let start = op.from.isEmpty && op.to.isEmpty ? parser.day(from: op.date) : parser.day(from: op.from)
        return start.map { .since(calendar.dayString(from: $0)) } ?? .all
    }
}
