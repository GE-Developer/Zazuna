//
//  ShowWorth.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ShowWorth: AssistantTool {
    func run(_ op: AssistantOp, maps: ContextMaps, snapshot: AssistantSnapshot) -> ToolOutput {
        let code = snapshot.currency.baseCode
        let worth = snapshot.worth
        let hasWorth = !snapshot.assets.isEmpty || worth.balance != nil || !snapshot.openDebts(of: .borrowed).isEmpty
        let money = { (key: CardFigureKey, amount: Decimal) in CardFigure(key: key, value: AssistantResults.money(amount, code: code)) }
        let balance = worth.balance.map { money(.balance, $0) } ?? CardFigure(key: .balanceState, value: .text(ShowOutlook.balanceState(in: snapshot)))
        let assets = snapshot.assets.isEmpty ? nil : money(.assets, worth.assets.amount)
        let debts = worth.borrowed.amount > 0 ? money(.debts, worth.borrowed.amount) : nil
        let lent = worth.lent.amount > 0 ? money(.lent, worth.lent.amount) : nil
        var card = ShowTool.card(.worth, snapshot: snapshot)
        
        card.isBalanceOff = !snapshot.isBalanceOn
        guard hasWorth || !snapshot.openDebts(of: .lent).isEmpty else {
            let line = ShowTool.line(.worth, op: op, parts: ["no assets, balance or debts yet"])
            return ShowTool.output(card, section: ResultSection(opLine: line, rows: [], facts: ShowTool.facts(of: [balance], row: nil, currency: snapshot.currency)), isEmpty: true)
        }
        
        card.figures = [
            hasWorth ? money(.netWorth, worth.net) : nil,
            assets,
            balance,
            debts,
            lent,
            worth.cash.flatMap { $0.amount > 0 ? money(.cash, $0.amount) : nil },
            worth.unvaluedCount > 0 ? CardFigure(key: .noValue, value: .count(worth.unvaluedCount)) : nil,
            worth.excludedCount > 0 ? CardFigure(key: .noRate, value: .count(worth.excludedCount)) : nil
        ].compactMap(\.self)
        
        var section = ResultSection(opLine: ShowTool.line(.worth, op: op, parts: ["values of assets are entered by the user"]), rows: [], facts: [])
        if hasWorth {
            section.facts.append(WorthFacts.net(of: worth, code: code))
        }
        if let assets {
            section.facts.append(ResultFact(label: worth.cash == nil ? ShowTool.label(of: .assets) : "assets without cash and deposits", value: assets.value))
        }
        section.facts += ShowTool.facts(of: [balance, debts, lent].compactMap(\.self), row: nil, currency: snapshot.currency)
        section.facts += WorthFacts.cash(of: worth, code: code)
        section.facts += besides(worth, code: code)
        section.facts += WorthFacts.excluded(from: worth)
        return ShowTool.output(card, section: section)
    }
    
    private func besides(_ worth: Worth, code: String) -> [ResultFact] {
        let label = worth.balance == nil ? "saved in goals in total" : "saved in goals in total, already part of the balance"
        let saved = worth.saved.amount > 0 ? ResultFact(label: label, value: AssistantResults.money(worth.saved.amount, code: code)) : nil
        let counts = [
            (label: "debts without a rate, left out of the total owed to the user", count: worth.lent.excludedCount),
            (label: "assets without a value, left out of the net worth", count: worth.unvaluedCount)
        ]
        return [saved].compactMap(\.self) + counts.filter { $0.count > 0 }.map { ResultFact(label: $0.label, value: .count($0.count)) }
    }
}
