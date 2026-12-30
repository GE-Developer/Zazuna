//
//  ShowRate.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ShowRate: AssistantTool {
    func run(_ op: AssistantOp, maps: ContextMaps, snapshot: AssistantSnapshot) -> ToolOutput {
        let currency = snapshot.currency
        let parser = AIValueParser(calendar: snapshot.calendar)
        let source = op.currency.isEmpty ? currency.baseCode : parser.code(from: op.currency)
        let named = op.toCurrency.isEmpty ? currency.baseCode : parser.code(from: op.toCurrency)
        let target = named == source ? [snapshot.entryCode, "USD", "EUR"].first { $0 != source } ?? named : named
        let asked = MoneyValue(amount: parser.amount(from: op.amount) ?? 1, code: source)
        var card = ShowTool.card(.rate, snapshot: snapshot)
        
        guard
            let converted = currency.convert(asked.amount, from: source, to: target),
            let direct = currency.convert(1, from: source, to: target),
            let inverse = currency.convert(1, from: target, to: source),
            let updatedAt = currency.rates?.updatedAt
        else {
            let codes = [source, target].filter { currency.convert(1, from: $0, to: currency.baseCode) == nil }.compactMap(\.nonEmpty)
            let part = "\(ShowOutlook.noRate) for \(AssistantResults.listed(codes).nonEmpty ?? "this currency")"
            return ShowTool.output(card, section: ResultSection(opLine: ShowTool.line(.rate, op: op, parts: [part]), rows: [], facts: []), isEmpty: true)
        }
        
        let isDirect = direct >= 1
        let rate = isDirect ? MoneyValue(amount: direct, code: target) : MoneyValue(amount: inverse, code: source)
        let day = snapshot.calendar.dayString(from: updatedAt)
        card.query = ShowQuery(amount: asked, toCurrency: target)
        card.figures = [
            CardFigure(key: .asked, value: .money(asked)),
            CardFigure(key: .converted, value: AssistantResults.money(converted, code: target)),
            CardFigure(key: .rate, value: .money(rate)),
            CardFigure(key: .ratesDay, value: .day(day))
        ]
        
        return ShowTool.output(card, section: ResultSection(opLine: ShowTool.line(.rate, op: op, parts: []), rows: [], facts: [
            ResultFact(label: "asked amount", value: .money(asked)),
            ResultFact(label: "converted", value: AssistantResults.money(converted, code: target)),
            ResultFact(label: "one \(isDirect ? source : target)", value: .money(rate)),
            ResultFact(label: "rates updated on", value: .day(day))
        ]))
    }
}
