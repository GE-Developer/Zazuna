//
//  GoalCalculator.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct GoalCalculator {
    typealias Conversion = TotalsCalculator.Conversion
    typealias Exchange = ConversionCalculator.Exchange
    
    var calendar = Calendar.zazuna
    
    private let conversion = ConversionCalculator()
    private let paceMonths = 3
    
    // MARK: - Amounts
    
    func amount(of move: GoalMove, in code: String, exchange: Exchange) -> Decimal? {
        conversion.amount(of: move, in: code, exchange: exchange)
    }
    
    func snapshot(of move: GoalMove, goalCode: String, exchange: Exchange) -> GoalMove {
        var move = move
        move.goalCode = goalCode
        move.goalAmount = conversion.snapshot(of: move.amount, from: move.currencyCode, to: goalCode, exchange: exchange)
        return move
    }
    
    func edited(_ draft: GoalMove, amount: Decimal?, from initial: GoalMove, goalCode: String, exchange: Exchange) -> GoalMove {
        var edited = draft
        edited.note = draft.note.trimmingCharacters(in: .whitespacesAndNewlines)
        edited.amount = amount ?? 0
        edited.day = calendar.startOfDay(for: draft.day)
        
        let isRepriced = edited.amount != initial.amount
            || edited.currencyCode != initial.currencyCode
            || edited.goalCode != goalCode
            || edited.goalAmount == nil
        
        return isRepriced ? snapshot(of: edited, goalCode: goalCode, exchange: exchange) : edited
    }
    
    func balance(of moves: [GoalMove], code: String, exchange: Exchange) -> GoalBalance {
        moves.reduce(into: GoalBalance()) { balance, move in
            guard let amount = amount(of: move, in: code, exchange: exchange) else {
                balance.excludedCount += 1
                return
            }
            
            switch move.kind {
            case .deposit: balance.deposited += amount
            case .withdrawal: balance.withdrawn += amount
            }
        }
    }
    
    func monthlyDeposits(_ moves: [GoalMove], code: String, today: Date, exchange: Exchange) -> Decimal {
        let start = calendar.date(byAdding: .month, value: -paceMonths, to: today) ?? today
        return balance(of: moves.filter { $0.day >= start }, code: code, exchange: exchange).deposited / Decimal(paceMonths)
    }
    
    // MARK: - Progress
    
    func remaining(of goal: Goal, saved: Decimal) -> Decimal? {
        goal.target.map { max($0 - saved, 0) }
    }
    
    func progress(of goal: Goal, saved: Decimal) -> Double? {
        guard let target = goal.target, target > 0 else { return nil }
        return min(max((saved / target).double, 0), 1)
    }
    
    func isReached(_ goal: Goal, saved: Decimal) -> Bool {
        guard let target = goal.target, target > 0 else { return false }
        return saved >= target
    }
    
    func isOverdue(_ goal: Goal, saved: Decimal, today: Date) -> Bool {
        guard let deadline = goal.deadline, goal.target != nil, !goal.isCompleted, !isReached(goal, saved: saved) else { return false }
        return calendar.startOfDay(for: deadline) < calendar.startOfDay(for: today)
    }
    
    func status(of goal: Goal, saved: Decimal, today: Date) -> GoalStatus {
        if goal.isCompleted { return .completed }
        if isReached(goal, saved: saved) { return .reached }
        if isOverdue(goal, saved: saved, today: today) { return .overdue }
        return .saving
    }
    
    func reachedDay(of goal: Goal, moves: [GoalMove], exchange: Exchange) -> Date? {
        guard let target = goal.target, target > 0 else { return nil }
        
        let ordered = moves.sorted { ($0.day, $0.createdAt) < ($1.day, $1.createdAt) }
        var saved: Decimal = 0
        var reached: Date?
        
        for move in ordered {
            guard let amount = amount(of: move, in: goal.currencyCode, exchange: exchange) else { continue }
            
            saved += move.kind.sign * amount
            reached = saved >= target ? reached ?? move.day : nil
        }
        
        return reached
    }
    
    func monthlyNeed(of goal: Goal, saved: Decimal, today: Date) -> Decimal? {
        guard
            let deadline = goal.deadline,
            let remaining = remaining(of: goal, saved: saved),
            remaining > 0,
            !isOverdue(goal, saved: saved, today: today)
        else { return nil }
        
        return remaining / Decimal(calendar.monthCount(until: deadline, today: today))
    }
    
    func sorted(_ goals: [Goal], saved: [UUID: Decimal]) -> [Goal] {
        goals.sorted { first, second in
            let firstReached = isReached(first, saved: saved[first.id] ?? 0)
            let secondReached = isReached(second, saved: saved[second.id] ?? 0)
            guard firstReached == secondReached else { return firstReached }
            
            return (first.deadline ?? .distantFuture, first.createdAt) < (second.deadline ?? .distantFuture, second.createdAt)
        }
    }
    
    func sortedByCompletion(_ goals: [Goal]) -> [Goal] {
        goals.sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }
    }
    
    // MARK: - Splits
    
    func suggestion(free: Decimal, remaining: Decimal?) -> Decimal {
        let free = max(free, 0)
        guard let remaining, remaining > 0 else { return free }
        return min(free, remaining)
    }
    
    func rule(
        _ splits: [UUID: Decimal],
        for amount: Decimal,
        goals: [Goal],
        remaining: (Goal) -> Decimal? = { _ in nil }
    ) -> [GoalShare] {
        var free = amount
        
        return goals.compactMap { goal in
            guard let wanted = splits[goal.id], wanted > 0, free > 0 else { return nil }
            
            let share = min(wanted, free, remaining(goal) ?? wanted)
            guard share > 0 else { return nil }
            
            free -= share
            return GoalShare(goalID: goal.id, amount: share)
        }
    }
    
    func setAside(
        _ moves: [GoalMove],
        incomes: [UUID: Spend],
        baseCode: String,
        convert: Conversion
    ) -> [Date: Decimal] {
        moves.reduce(into: [:]) { months, move in
            guard
                move.kind == .deposit,
                let id = move.incomeID,
                let income = incomes[id],
                let amount = baseAmount(of: move, income: income, baseCode: baseCode, convert: convert)
            else { return }
            
            months[calendar.monthStart(of: income.day), default: 0] += amount
        }
    }
    
    private func baseAmount(
        of move: GoalMove,
        income: Spend,
        baseCode: String,
        convert: Conversion
    ) -> Decimal? {
        guard income.amount > 0 else { return nil }
        
        if income.baseCode == baseCode, let base = income.baseAmount {
            return min(move.amount, income.amount) * base / income.amount
        }
        
        return convert(min(move.amount, income.amount), income.currencyCode)
    }
}
