//
//  AssistantPlanNormalizer.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum AssistantPlanNormalizer {
    private static let opLimit = 6
    private static let refLimit = 10
    private static let recordLimit = 10
    
    static func normalize(_ plan: AssistantPlan, maps: ContextMaps) -> AssistantPlan {
        let ops = plan.ops.prefix(opLimit).compactMap { normalized($0, maps: maps) }
        let cutRecords = plan.ops.prefix(opLimit).filter { $0.kind == .add }.reduce(0) { $0 + max($1.records.count - recordLimit, 0) }
        
        return AssistantPlan(
            ops: ops,
            text: plan.text.trimmingCharacters(in: .whitespacesAndNewlines),
            leftOut: plan.leftOut + plan.ops.count - ops.count + cutRecords
        )
    }
    
    private static func normalized(_ op: AssistantOp, maps: ContextMaps) -> AssistantOp? {
        var op = op
        let list = items(for: op, in: maps)
        op.ref = index(op.ref, in: list)
        op.refs = Array(indexes(op.refs, in: list).prefix(refLimit))
        op.categories = indexes(op.categories, in: maps.categories)
        op.payments = indexes(op.payments, in: maps.payments)
        op.records = op.kind == .add ? op.records.prefix(recordLimit).map { checked($0, maps: maps) } : []
        op.fields = op.kind == .edit ? op.fields.map { checked($0, maps: maps) } : nil
        if op.all {
            op.pick = .none
        }
        return fits(op) ? op : nil
    }
    
    private static func fits(_ op: AssistantOp) -> Bool {
        switch op.kind {
        case .search, .review:
            return true
        case .show:
            return op.showType != nil
        case .add:
            return !op.records.isEmpty
        case .edit:
            guard let target = op.targetType, target != .imports else { return false }
            return target != .settings || (op.setting != nil && !op.value.isEmpty)
        case .act:
            guard let action = op.action, let target = op.targetType else { return false }
            return targets(of: action).contains(target)
        case .delete:
            guard let target = op.targetType else { return false }
            return ![.category, .imports, .settings].contains(target)
        case .open:
            return op.screen != nil || op.targetType != nil
        }
    }
    
    private static func targets(of action: ActKind) -> [TargetType] {
        switch action {
        case .pause, .resume: [.subscription, .bill, .regularIncome]
        case .markPaid: [.subscription, .bill]
        case .receive, .skip, .unskip: [.regularIncome]
        case .complete, .reopen: [.goal]
        case .repeatToday: [.spend, .income, .ledgerEntry]
        case .adjustBalance: [.balance]
        case .change: []
        }
    }
    
    private static func items(for op: AssistantOp, in maps: ContextMaps) -> [Int: UUID] {
        if let target = op.targetType {
            switch target {
            case .subscription, .bill: return maps.payments
            case .regularIncome: return maps.plans
            case .goal, .goalMove: return maps.goals
            case .debt, .repayment: return maps.debts
            case .asset, .ledgerEntry: return maps.assets
            case .category: return maps.categories
            case .spend, .income, .balance, .imports, .settings: return [:]
            }
        }
        switch op.showType {
        case .payments?: return maps.payments
        case .plans?, .expected?: return maps.plans
        case .goals?: return maps.goals
        case .debts?: return maps.debts
        case .assets?: return maps.assets
        default: return [:]
        }
    }
    
    private static func checked(_ fields: DraftFields, maps: ContextMaps) -> DraftFields {
        var fields = fields
        fields.category = index(fields.category, in: maps.categories)
        fields.goal = index(fields.goal, in: maps.goals)
        fields.asset = index(fields.asset, in: maps.assets)
        fields.debt = index(fields.debt, in: maps.debts)
        return fields
    }
    
    private static func index(_ value: Int, in items: [Int: UUID]) -> Int {
        items[value] == nil ? 0 : value
    }
    
    private static func indexes(_ values: [Int], in items: [Int: UUID]) -> [Int] {
        var seen = Set<Int>()
        return values.filter { items[$0] != nil && seen.insert($0).inserted }
    }
}
