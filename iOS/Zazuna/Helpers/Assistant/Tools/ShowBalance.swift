//
//  ShowBalance.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ShowBalance: AssistantTool {
    private let historyLimit = 5
    
    func run(_ op: AssistantOp, maps: ContextMaps, snapshot: AssistantSnapshot) -> ToolOutput {
        let calendar = snapshot.calendar
        let records = snapshot.balanceRecords
        var card = ShowTool.card(.balance, snapshot: snapshot)
        
        guard snapshot.isBalanceOn else {
            card.isBalanceOff = true
            return ShowTool.output(card, section: ResultSection(opLine: ShowTool.line(.balance, op: op, parts: ["off"]), rows: [], facts: []))
        }
        guard let latest = records.last else {
            return ShowTool.output(card, section: ResultSection(opLine: ShowTool.line(.balance, op: op, parts: ["not set up"]), rows: [], facts: []), isEmpty: true)
        }
        
        let summary = snapshot.balance?.summary
        let code = snapshot.balance?.baseCode ?? snapshot.currency.baseCode
        let excluded = summary?.excludedCount ?? 0
        let isStart = records.count == 1
        let base = isStart ? "the start" : "the last correction"
        
        card.figures = [
            summary?.amount.map { CardFigure(key: .balance, value: AssistantResults.money($0, code: code)) },
            CardFigure(key: .lastCorrection, value: .day(calendar.dayString(from: latest.day))),
            excluded > 0 ? CardFigure(key: .noRate, value: .count(excluded)) : nil
        ].compactMap(\.self)
        card.items = records.reversed().prefix(historyLimit).map { .balanceRecord($0.id) }
        
        let movement = snapshot.balance?.movement
        let difference = summary?.amount.flatMap { amount in snapshot.currency.toBase(latest.amount, from: latest.currencyCode).map { amount - $0 } } ?? 0
        let isExplained = difference != 0 && movement.map { $0.received - $0.spent } == difference
        let parts = isExplained ? ["what was spent and received since then makes the whole difference"] : []
        let facts = [
            summary?.amount.map { ResultFact(label: "balance", value: AssistantResults.money($0, code: code)) },
            ResultFact(label: isStart ? "started on" : "last correction on", value: .day(calendar.dayString(from: latest.day))),
            ResultFact(label: isStart ? "balance at the start" : "balance set at the last correction", value: AssistantResults.money(latest.amount, code: latest.currencyCode)),
            difference == 0 ? nil : ResultFact(label: "balance \(difference < 0 ? "below" : "above") \(base) by", value: AssistantResults.money(abs(difference), code: code)),
            movement.map { ResultFact(label: "spent since \(base), subscriptions and bills included", value: AssistantResults.money($0.spent, code: code)) },
            movement.map { ResultFact(label: "received since \(base)", value: AssistantResults.money($0.received, code: code)) },
            excluded > 0 ? ResultFact(label: "records without a rate", value: .count(excluded)) : nil
        ].compactMap(\.self)
        
        return ShowTool.output(card, section: ResultSection(opLine: ShowTool.line(.balance, op: op, parts: parts), rows: [], facts: facts))
    }
}
