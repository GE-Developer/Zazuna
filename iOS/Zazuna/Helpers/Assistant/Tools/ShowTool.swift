//
//  ShowTool.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ShowTool: AssistantTool {
    private static let convertedKeys: Set<CardFigureKey> = [.amount, .saved, .left, .value, .asked]
    
    static func card(_ type: ShowType, snapshot: AssistantSnapshot) -> ShowCard {
        ShowCard(type: type, day: snapshot.calendar.dayString(from: snapshot.today))
    }
    
    static func line(_ type: ShowType, op: AssistantOp, parts: [String]) -> String {
        let head = "show \(type.rawValue)" + (op.intent == .explain ? " explain" : "")
        return parts.isEmpty ? head : head + ": " + parts.joined(separator: "; ")
    }
    
    static func output(_ card: ShowCard, section: ResultSection, isEmpty: Bool = false) -> ToolOutput {
        ToolOutput(cards: [.show(card)], section: section, isEmpty: isEmpty)
    }
    
    static func missing(_ card: ShowCard, op: AssistantOp) -> ToolOutput {
        output(card, section: ResultSection(opLine: line(card.type, op: op, parts: ["not found"]), rows: [], facts: []), isEmpty: true)
    }
    
    static func facts(of figures: [CardFigure], row: Int?, side: DebtKind? = nil, currency: CurrencySnapshot) -> [ResultFact] {
        figures.flatMap { figure -> [ResultFact] in
            let label = side.flatMap { self.label(of: figure.key, side: $0) } ?? label(of: figure.key)
            guard convertedKeys.contains(figure.key), case .money(let money) = figure.value else {
                return [ResultFact(row: row, label: label, value: figure.value)]
            }
            return AssistantResults.money(money.amount, code: money.code, label: label, row: row, currency: currency)
        }
    }
    
    static func label(of key: CardFigureKey, side: DebtKind) -> String? {
        let isMine = side == .borrowed
        return switch key {
        case .left: "still owed \(isMine ? "by" : "to") the user"
        case .repaid: "paid back \(isMine ? "by" : "to") the user"
        case .needPerMonth: isMine ? "need a month from the user" : nil
        default: nil
        }
    }
    
    static func label(of key: CardFigureKey) -> String {
        switch key {
        case .total: "total"
        case .count: "count"
        case .cost: "cost"
        case .status: "status"
        case .nextCharge: "next charge on"
        case .nextIncome: "next income on"
        case .endDate: "end date"
        case .chargesLeft: "charges left"
        case .sumLeft: "sum left"
        case .totalPaid: "total paid"
        case .expected: "expected incomes in total"
        case .saved: "saved so far"
        case .target: "target"
        case .left: "left"
        case .needPerMonth: "need a month"
        case .deadline: "deadline"
        case .reachedOn: "reached on"
        case .amount: "amount"
        case .repaid: "repaid"
        case .dueDate: "due date"
        case .repaidOn: "repaid on"
        case .value: "value"
        case .share: "share of assets"
        case .income: "journal income"
        case .expense: "journal expense"
        case .net: "net"
        case .yield: "yield a year"
        case .ownCost: "own cost a month"
        case .balance: "balance now"
        case .lastCorrection: "last correction on"
        case .noRate: "without a rate"
        case .noValue: "without a value"
        case .netWorth: "net worth"
        case .assets: "value of assets in total"
        case .cash: "cash and deposit assets"
        case .debts: "owed by the user in total"
        case .lent: "owed to the user in total"
        case .putAside: "put aside in the period"
        case .takenOut: "taken out in the period"
        case .paidBack: "repaid in the period"
        case .askedPerMonth: "asked amount a month"
        case .monthsNeeded: "months at the asked amount"
        case .reachedIn: "reached in"
        case .askedDay: "asked date"
        case .needByAsked: "need a month by the asked date"
        case .until: "until"
        case .days: "days until then"
        case .balanceState: "balance"
        case .payments: "payments to come"
        case .incomes: "expected incomes"
        case .lowest: "lowest balance until then, payments and expected incomes only"
        case .lowestDay: "lowest balance until then, payments and expected incomes only, on"
        case .usualLowest: "lowest balance until then, with usual one-time spending"
        case .usualLowestDay: "lowest balance until then, with usual one-time spending, on"
        case .onDay: "balance on that day"
        case .perDay: "free a day until then"
        case .asked: "asked amount"
        case .afterAsked: "lowest balance after the asked amount"
        case .fit: "asked amount fits"
        case .lasts: "money lasts until then"
        case .shortBy: "short by"
        case .converted: "converted"
        case .rate: "exchange rate"
        case .ratesDay: "rates updated on"
        case .risen: "price rises in the last \(SignalFinder.days) days"
        case .twins: "payments listed more than once"
        case .repeats: "expenses recorded more than once"
        case .overdueGoals: "overdue goals"
        case .overdueDebts: "overdue debts"
        case .unpriced: "active payments without a price"
        }
    }
    
    func run(_ op: AssistantOp, maps: ContextMaps, snapshot: AssistantSnapshot) -> ToolOutput {
        switch op.showType {
        case .payments: ShowPayments().run(op, maps: maps, snapshot: snapshot)
        case .plans, .expected: ShowPlans().run(op, maps: maps, snapshot: snapshot)
        case .upcoming: ShowUpcoming().run(op, maps: maps, snapshot: snapshot)
        case .goals: ShowGoals().run(op, maps: maps, snapshot: snapshot)
        case .debts: ShowDebts().run(op, maps: maps, snapshot: snapshot)
        case .assets: ShowAssets().run(op, maps: maps, snapshot: snapshot)
        case .balance: ShowBalance().run(op, maps: maps, snapshot: snapshot)
        case .categories, .settings, .imports: ShowLists().run(op, maps: maps, snapshot: snapshot)
        case .outlook: ShowOutlook().run(op, maps: maps, snapshot: snapshot)
        case .rate: ShowRate().run(op, maps: maps, snapshot: snapshot)
        case .worth: ShowWorth().run(op, maps: maps, snapshot: snapshot)
        case .signals: ShowSignals().run(op, maps: maps, snapshot: snapshot)
        case nil: ToolOutput(isEmpty: true)
        }
    }
}
