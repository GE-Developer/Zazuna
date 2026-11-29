//
//  GoalSplitChoices.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct GoalSplitChoices {
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    private let store = GoalStore.shared
    private let moves = GoalMoveStore.shared
    private let service = GoalService()
    private let calculator = GoalCalculator()
    
    func goals(keeping draft: GoalSplitDraft) -> [Goal] {
        store.activeGoals.filter { goal in
            draft.isSelected(goal.id) || !calculator.isReached(goal, saved: service.saved(in: goal))
        }
    }
    
    func suggestion(for goal: Goal, free: Decimal, code: String) -> Decimal {
        calculator.suggestion(free: free, remaining: service.remaining(of: goal, in: code))
    }
    
    func hint(free: Decimal?, draft: GoalSplitDraft, reserved: Decimal = 0, code: String, fallback: String?) -> String? {
        let reservedText = reserved > 0
            ? String(format: L10n("Goals.split.reserved"), money.trimmedStrings(reserved, code: code).full)
            : nil
        
        guard let free, !draft.isEmpty || reserved > 0 else { return [reservedText, fallback].joinedHint }
        
        guard free >= 0 else {
            let over = String(format: L10n("Goals.split.over"), money.trimmedStrings(-free, code: code).full)
            return [over, reservedText].joinedHint
        }
        
        let left = draft.isEmpty ? nil : String(format: L10n("Goals.split.left"), money.trimmedStrings(free, code: code).full)
        return [left, reservedText, fallback].joinedHint
    }
    
    func lockedAmount(ofIncome id: UUID) -> Decimal {
        service.lockedAmount(ofIncome: id)
    }
    
    func shares(ofIncome id: UUID) -> [GoalShare] {
        let parts = Dictionary(grouping: moves.parts(ofIncome: id), by: \.goalID)
        
        return store.activeGoals.compactMap { goal in
            parts[goal.id].map { GoalShare(goalID: goal.id, amount: $0.reduce(0) { $0 + $1.amount }) }
        }
    }
    
    func planShares(_ splits: [UUID: Decimal]) -> [GoalShare] {
        store.activeGoals.compactMap { goal in splits[goal.id].map { GoalShare(goalID: goal.id, amount: $0) } }
    }
    
    func rule(_ draft: GoalSplitDraft, keeping splits: [UUID: Decimal]) -> [UUID: Decimal] {
        let shown = Set(goals(keeping: draft).map(\.id))
        let alive = Set(store.activeGoals.map(\.id) + store.lockedGoals.map(\.id))
        let hidden = splits.filter { alive.contains($0.key) && !shown.contains($0.key) }
        return hidden.merging(draft.rule) { _, new in new }
    }
    
    func ruleShares(_ splits: [UUID: Decimal], amount: Decimal?, code: String) -> [GoalShare] {
        let open = goals(keeping: GoalSplitDraft())
        
        guard let amount, amount > 0 else {
            return open.compactMap { goal in splits[goal.id].map { GoalShare(goalID: goal.id, amount: $0) } }
        }
        
        return calculator.rule(splits, for: amount, goals: open) { service.remaining(of: $0, in: code) }
    }
}

// MARK: - Hint
extension [String?] {
    fileprivate var joinedHint: String? {
        let texts = compactMap(\.self)
        return texts.isEmpty ? nil : texts.joined(separator: " ")
    }
}
