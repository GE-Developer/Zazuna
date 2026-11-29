//
//  GoalSplitDraft.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct GoalSplitDraft {
    var parts: [GoalSplitPart]
    
    var shares: [GoalShare] {
        parts.compactMap { part in
            guard let amount = part.amount.value, amount > 0 else { return nil }
            return GoalShare(goalID: part.goalID, amount: amount)
        }
    }
    
    var allocated: Decimal {
        shares.reduce(0) { $0 + $1.amount }
    }
    
    var rule: [UUID: Decimal] {
        Dictionary(shares.map { ($0.goalID, $0.amount) }) { first, _ in first }
    }
    
    var hasChanges: Bool {
        Set(shares) != Set(initial)
    }
    
    var isEmpty: Bool {
        parts.isEmpty
    }
    
    var texts: [String] {
        parts.map(\.amount.text)
    }
    
    private var initial: [GoalShare]
    
    init(_ shares: [GoalShare] = []) {
        parts = shares.map { GoalSplitPart(goalID: $0.goalID, amount: AmountInput($0.amount > 0 ? $0.amount : nil)) }
        initial = shares.filter { $0.amount > 0 }
    }
    
    func isSelected(_ goalID: UUID) -> Bool {
        parts.contains { $0.goalID == goalID }
    }
    
    mutating func toggle(_ goalID: UUID) {
        if let index = parts.firstIndex(where: { $0.goalID == goalID }) {
            parts.remove(at: index)
        } else {
            parts.append(GoalSplitPart(goalID: goalID, amount: AmountInput(nil), autoText: ""))
        }
    }
    
    mutating func setText(_ text: String, of goalID: UUID) {
        guard let index = parts.firstIndex(where: { $0.goalID == goalID }) else { return }
        parts[index].amount.text = text
    }
    
    mutating func sanitize(_ goalID: UUID, for code: String) {
        guard let index = parts.firstIndex(where: { $0.goalID == goalID }) else { return }
        parts[index].amount.sanitize(for: code)
    }
    
    mutating func rebalance(total: Decimal, reserved: Decimal, code: String, cap: (UUID, Decimal) -> Decimal) {
        let manual = parts.filter { !$0.isAuto }.reduce(Decimal(0)) { $0 + ($1.amount.value ?? 0) }
        var free = max(total - reserved - manual, 0)
        
        for index in parts.indices where parts[index].isAuto {
            let share = free > 0 ? cap(parts[index].goalID, free) : 0
            
            if share > 0 {
                parts[index].amount.fill(share)
                parts[index].amount.sanitize(for: code)
            } else {
                parts[index].amount.text = ""
            }
            
            parts[index].autoText = parts[index].amount.text
            free -= parts[index].amount.value ?? 0
        }
    }
    
    mutating func reset(to shares: [GoalShare]) {
        guard Set(shares) != Set(initial) else { return }
        
        parts = shares.map { GoalSplitPart(goalID: $0.goalID, amount: AmountInput($0.amount > 0 ? $0.amount : nil)) }
        initial = shares.filter { $0.amount > 0 }
    }
}
