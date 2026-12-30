//
//  ReviewTool.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ReviewTool: AssistantTool {
    func run(_ op: AssistantOp, maps: ContextMaps, snapshot: AssistantSnapshot) -> ToolOutput {
        let calendar = snapshot.calendar
        let builder = ReviewBuilder(snapshot: snapshot)
        let history = builder.months()
        let current = calendar.monthStart(of: snapshot.today)
        let named = AIValueParser(calendar: calendar).day(from: op.month + "-01").map { calendar.monthStart(of: $0) }
        let last = calendar.date(byAdding: .month, value: -1, to: current) ?? current
        let month = min(named ?? max(last, history.first?.start ?? last), current)
        
        guard month < current else {
            return SearchTool().run(SearchQuery(group: .category, preset: .thisMonth), snapshot: snapshot)
        }
        
        guard let flow = history.first(where: { $0.start == month }), builder.hasRecords(flow) else {
            let monthText = calendar.monthString(from: month)
            let card = ReviewCard(month: monthText, day: calendar.dayString(from: snapshot.today), baseCode: snapshot.currency.baseCode)
            let section = ResultSection(opLine: "review: no records in the month", rows: [], facts: [ResultFact(label: "month", value: .month(monthText))])
            return ToolOutput(cards: [.review(card)], section: section, isEmpty: true)
        }
        
        return ToolOutput(
            cards: [.review(builder.card(of: month, history: history))],
            section: builder.section(of: month, history: history)
        )
    }
}
