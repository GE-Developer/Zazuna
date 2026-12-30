//
//  DeleteTool.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct DeleteTool: AssistantTool {
    func run(_ op: AssistantOp, maps: ContextMaps, snapshot: AssistantSnapshot) -> ToolOutput {
        guard let type = op.targetType, ![.category, .imports, .settings].contains(type) else { return ToolOutput() }
        
        let resolution = AssistantSelector.resolve(op, type: type, maps: maps, snapshot: snapshot)
        let isItem = resolution.refs.contains { AssistantSelector.itemID(of: $0) != nil }
        if [.subscription, .bill].contains(type), AssistantSelector.targetsDays(of: op, type: type), !isItem {
            return OpenTool.instead(of: op, maps: maps, snapshot: snapshot)
        }
        
        let rows = resolution.refs.map { WriteTarget(ref: $0, words: RecordWords.text(of: $0, snapshot: snapshot), name: RecordWords.title(of: $0, snapshot: snapshot)) }
        let isBulk = op.all && [.spend, .income, .subscription, .bill].contains(type)
        let card = DeletionCard(
            type: type,
            rows: rows,
            isBulk: isBulk && rows.count > 1 && !resolution.isNarrowed,
            isNarrowed: resolution.isNarrowed,
            isEvery: op.all ? true : nil,
            total: resolution.isNarrowed ? resolution.total : nil,
            query: AssistantSelector.query(of: op, type: type, maps: maps, calendar: snapshot.calendar)
        )
        return ToolOutput(cards: [.deletion(card)], isEmpty: rows.isEmpty)
    }
}
