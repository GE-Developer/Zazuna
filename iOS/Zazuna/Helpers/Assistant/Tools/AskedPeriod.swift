//
//  AskedPeriod.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct AskedPeriod {
    let isAsked: Bool
    
    private let window: DateInterval
    private let isAllTime: Bool
    private let calendar: Calendar
    
    init?(_ op: AssistantOp, snapshot: AssistantSnapshot, usual: DateInterval? = nil) {
        let query = SearchTool.query(
            of: AssistantOp(kind: .search, from: op.from, to: op.to, span: op.span),
            maps: ContextMaps(),
            incomes: snapshot.incomes,
            today: snapshot.today,
            calendar: snapshot.calendar
        )
        isAsked = op.span != nil || !query.from.isEmpty || !query.to.isEmpty
        let asked = isAsked ? SearchEngine(calendar: snapshot.calendar, today: snapshot.today).window(of: query) : usual
        guard let asked else { return nil }
        
        window = asked
        isAllTime = isAsked && query.preset == .allTime
        calendar = snapshot.calendar
    }
    
    func contains(_ day: Date) -> Bool {
        window.start <= day && day < window.end
    }
    
    func show(_ figures: [CardFigure], items: [TargetRef], first day: Date?, limit: Int, in card: inout ShowCard) -> ResultFact {
        let start = isAllTime ? day ?? window.start : window.start
        let last = calendar.date(byAdding: .day, value: -1, to: window.end) ?? start
        let from = calendar.dayString(from: start)
        let to = calendar.dayString(from: last)
        
        card.query.from = isAsked ? from : ""
        card.query.to = isAsked ? to : ""
        card.figures = figures + [CardFigure(key: .count, value: .count(items.count))]
        card.items = Array(items.prefix(limit))
        return ResultFact(label: "period", value: .period(from: from, to: to))
    }
}
