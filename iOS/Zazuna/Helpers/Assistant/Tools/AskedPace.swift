//
//  AskedPace.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct AskedPace {
    private(set) var figures: [CardFigure] = []
    private(set) var notes: [String] = []
    
    private var amount: MoneyValue?
    private var date = ""
    
    private let left: Decimal
    private let code: String
    private let today: Date
    private let calendar: Calendar
    
    init(_ op: AssistantOp, left: Decimal, code: String, takesDate: Bool = true, snapshot: AssistantSnapshot) {
        self.left = left
        self.code = code
        today = snapshot.today
        calendar = snapshot.calendar
        guard left > 0 else { return }
        
        let parser = AIValueParser(calendar: calendar)
        if let asked = parser.money(from: op.amount, currency: op.currency, fallback: code) {
            amount = asked
            figures.append(CardFigure(key: .askedPerMonth, value: .money(asked)))
            
            if let perMonth = snapshot.currency.convert(asked.amount, from: asked.code, to: code) {
                figures += reached(at: perMonth)
            } else {
                notes.append("no exchange rate for \(asked.code)")
            }
        }
        
        if takesDate, let day = parser.day(from: op.date), let need = PaceCalculator(calendar: calendar).need(left: left, until: day, today: today) {
            date = calendar.dayString(from: day)
            figures += [
                CardFigure(key: .askedDay, value: .day(date)),
                CardFigure(key: .needByAsked, value: AssistantResults.money(need, code: code))
            ]
        }
    }
    
    func show(in card: inout ShowCard) {
        card.query.amount = amount
        card.query.date = date
        card.figures += figures
    }
    
    func facts(lately perMonth: Decimal, label: String, row: Int?) -> [ResultFact] {
        guard left > 0 else { return [] }
        
        let month = amount == nil ? reached(at: perMonth).last { $0.key == .reachedIn } : nil
        return [
            ResultFact(row: row, label: label, value: AssistantResults.money(perMonth, code: code)),
            month.map { ResultFact(row: row, label: "reached in, at the pace of late", value: $0.value) }
        ].compactMap(\.self)
    }
    
    private func reached(at perMonth: Decimal) -> [CardFigure] {
        let calculator = PaceCalculator(calendar: calendar)
        guard let months = calculator.months(left: left, perMonth: perMonth) else { return [] }
        
        let month = calculator.month(after: months, from: today)
        return [
            CardFigure(key: .monthsNeeded, value: .count(months)),
            month.map { CardFigure(key: .reachedIn, value: .month(calendar.monthString(from: $0))) }
        ].compactMap(\.self)
    }
}
