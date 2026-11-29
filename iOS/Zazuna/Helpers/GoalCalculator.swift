//
//  GoalCalculator.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct GoalCalculator {
    typealias Exchange = ConversionCalculator.Exchange
    
    var calendar = Calendar.zazuna
    
    private let conversion = ConversionCalculator()
    
    func amount(of move: GoalMove, in code: String, exchange: Exchange) -> Decimal? {
        conversion.amount(of: move, in: code, exchange: exchange)
    }
    
    func snapshot(of move: GoalMove, goalCode: String, exchange: Exchange) -> GoalMove {
        var move = move
        move.goalCode = goalCode
        move.goalAmount = conversion.snapshot(of: move.amount, from: move.currencyCode, to: goalCode, exchange: exchange)
        return move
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
    
    func remaining(of goal: Goal, saved: Decimal) -> Decimal? {
        goal.target.map { max($0 - saved, 0) }
    }
    
    func progress(of goal: Goal, saved: Decimal) -> Double? {
        guard let target = goal.target, target > 0 else { return nil }
        return min(max(NSDecimalNumber(decimal: saved / target).doubleValue, 0), 1)
    }
    
    func isReached(_ goal: Goal, saved: Decimal) -> Bool {
        guard let target = goal.target, target > 0 else { return false }
        return saved >= target
    }
    
    func isOverdue(_ goal: Goal, saved: Decimal, today: Date) -> Bool {
        guard let deadline = goal.deadline, goal.target != nil, !goal.isCompleted, !isReached(goal, saved: saved) else { return false }
        return calendar.startOfDay(for: deadline) < calendar.startOfDay(for: today)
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
    
    func monthCount(until deadline: Date, today: Date) -> Int {
        let start = calendar.dateComponents([.year, .month], from: today)
        let end = calendar.dateComponents([.year, .month], from: deadline)
        let months = ((end.year ?? 0) - (start.year ?? 0)) * 12 + (end.month ?? 0) - (start.month ?? 0)
        return max(months, 1)
    }
    
    func monthlyNeed(of goal: Goal, saved: Decimal, today: Date) -> Decimal? {
        guard
            let deadline = goal.deadline,
            let remaining = remaining(of: goal, saved: saved),
            remaining > 0,
            !isOverdue(goal, saved: saved, today: today)
        else { return nil }
        
        return remaining / Decimal(monthCount(until: deadline, today: today))
    }
    
    func sorted(_ goals: [Goal], saved: [UUID: Decimal], today: Date) -> [Goal] {
        goals.sorted { first, second in
            let firstReached = isReached(first, saved: saved[first.id] ?? 0)
            let secondReached = isReached(second, saved: saved[second.id] ?? 0)
            guard firstReached == secondReached else { return firstReached }
            
            switch (first.deadline, second.deadline) {
            case let (first?, second?) where first != second: return first < second
            case (.some, .none): return true
            case (.none, .some): return false
            default: return first.createdAt < second.createdAt
            }
        }
    }
    
    func allocated(_ shares: [GoalShare]) -> Decimal {
        shares.reduce(0) { $0 + max($1.amount, 0) }
    }
    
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
        convert: (Decimal, String) -> Decimal?
    ) -> [Date: Decimal] {
        moves.reduce(into: [:]) { months, move in
            guard
                move.kind == .deposit,
                let id = move.incomeID,
                let income = incomes[id],
                let month = calendar.dateInterval(of: .month, for: income.day)?.start,
                let amount = baseAmount(of: move, income: income, baseCode: baseCode, convert: convert)
            else { return }
            
            months[month, default: 0] += amount
        }
    }
    
    private func baseAmount(
        of move: GoalMove,
        income: Spend,
        baseCode: String,
        convert: (Decimal, String) -> Decimal?
    ) -> Decimal? {
        guard income.amount > 0 else { return nil }
        
        if income.baseCode == baseCode, let base = income.baseAmount {
            return min(move.amount, income.amount) * base / income.amount
        }
        
        return convert(min(move.amount, income.amount), income.currencyCode)
    }
}
