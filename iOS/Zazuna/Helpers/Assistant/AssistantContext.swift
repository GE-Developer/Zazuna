//
//  AssistantContext.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum AssistantContext {
    private typealias Numbered<Item> = (number: Int, name: String, item: Item)
    
    private static let listLimit = 200
    private static let categoryKinds: [CategoryKind] = [.spending, .income, .subscription, .expense]
    
    static func build(_ snapshot: AssistantSnapshot) -> (context: AIContext, maps: ContextMaps) {
        let calendar = snapshot.calendar
        let today = snapshot.today
        let goals = GoalCalculator(calendar: calendar)
        let debts = DebtCalculator(calendar: calendar)
        let moves = Dictionary(grouping: snapshot.moves, by: \.goalID)
        
        let categoryRefs = categories(of: snapshot.lists).map { number, name, category in
            AICategory(i: number, name: name, kind: KindCode(category.kind).rawValue)
        }
        let paymentRefs = numbered(snapshot.payments, name: \.name).map { number, name, payment in
            AIItemRef(i: number, name: name, kind: KindCode(payment.kind).rawValue, state: state(of: payment, today: today, calendar: calendar))
        }
        let planRefs = numbered(snapshot.plans, name: \.name).map { number, name, plan in
            AIItemRef(i: number, name: name, state: state(of: plan, today: today))
        }
        let goalRefs = numbered(snapshot.goals, name: \.name).map { number, name, goal in
            let saved = goals.balance(of: moves[goal.id] ?? [], code: goal.currencyCode, exchange: snapshot.currency.exchange).saved
            return AIItemRef(i: number, name: name, state: code(of: goals.status(of: goal, saved: saved, today: today)))
        }
        let debtRefs = numbered(snapshot.debts, name: \.name).map { number, name, debt in
            let repaid = debts.repaid(by: snapshot.debtPayments[debt.id] ?? [])
            return AIItemRef(i: number, name: name, kind: debt.kind.rawValue, state: code(of: debts.status(of: debt, repaid: repaid, today: today)))
        }
        let assetRefs = numbered(snapshot.assets, name: \.name).map { number, name, asset in
            AIItemRef(i: number, name: name, category: asset.category.rawValue)
        }
        
        var context = AIContext(language: snapshot.language, today: calendar.dayString(from: today), categories: categoryRefs)
        context.name = snapshot.name.map { AIText.clean($0, limit: AuthValidator.maxNameLength) }.flatMap { $0.isEmpty ? nil : $0 }
        context.payments = paymentRefs.isEmpty ? nil : paymentRefs
        context.plans = planRefs.isEmpty ? nil : planRefs
        context.goals = goalRefs.isEmpty ? nil : goalRefs
        context.debts = debtRefs.isEmpty ? nil : debtRefs
        context.assets = assetRefs.isEmpty ? nil : assetRefs
        return (context, maps(of: snapshot.lists))
    }
    
    static func maps(of lists: AssistantLists) -> ContextMaps {
        ContextMaps(
            categories: map(categories(of: lists)),
            payments: map(numbered(lists.payments, name: \.name)),
            plans: map(numbered(lists.plans, name: \.name)),
            goals: map(numbered(lists.goals, name: \.name)),
            debts: map(numbered(lists.debts, name: \.name)),
            assets: map(numbered(lists.assets, name: \.name))
        )
    }
    
    static func state(of payment: Payment, today: Date, calendar: Calendar) -> String {
        let day = calendar.startOfDay(for: today)
        if let last = payment.lastBillDate, calendar.startOfDay(for: last) < day { return "ended" }
        return payment.isArchived || payment.isPaused(on: day) ? "paused" : "active"
    }
    
    static func state(of plan: IncomePlan, today: Date) -> String {
        plan.isArchived || plan.isPaused(on: today) ? "paused" : "active"
    }
    
    static func code(of status: GoalStatus) -> String {
        switch status {
        case .saving: "saving"
        case .reached: "reached"
        case .overdue: "overdue"
        case .completed: "completed"
        }
    }
    
    static func code(of status: DebtStatus) -> String {
        switch status {
        case .repaying: "repaying"
        case .overdue: "overdue"
        case .repaid: "repaid"
        }
    }
    
    private static func categories(of lists: AssistantLists) -> [Numbered<PaymentCategory>] {
        let ordered = categoryKinds.flatMap { kind in lists.categories.filter { $0.kind == kind } }
        return numbered(ordered) { lists.categoryNames[$0.id] ?? "" }
    }
    
    private static func numbered<Item>(_ items: [Item], name: (Item) -> String) -> [Numbered<Item>] {
        items
            .map { (name: AIText.clean(name($0), limit: Metrics.nameLimit), item: $0) }
            .filter { !$0.name.isEmpty }
            .prefix(listLimit)
            .enumerated()
            .map { (number: $0.offset + 1, name: $0.element.name, item: $0.element.item) }
    }
    
    private static func map<Item: Identifiable>(_ items: [Numbered<Item>]) -> [Int: UUID] where Item.ID == UUID {
        Dictionary(uniqueKeysWithValues: items.map { ($0.number, $0.item.id) })
    }
}
