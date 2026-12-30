//
//  IncomePlanService.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct IncomePlanService {
    private let plans: IncomePlanStore
    private let incomes: SpendStore
    private let schedule: IncomeScheduleCalculator
    private let snapshot: @MainActor (Spend) -> Spend
    private let goals: GoalService?
    
    init(
        plans: IncomePlanStore = .shared,
        incomes: SpendStore = .incomes,
        calendar: Calendar = .zazuna,
        goals: GoalService? = nil,
        snapshot: @escaping @MainActor (Spend) -> Spend
    ) {
        self.plans = plans
        self.incomes = incomes
        self.snapshot = snapshot
        self.goals = goals
        schedule = IncomeScheduleCalculator(calendar: calendar)
    }
    
    func save(_ plan: IncomePlan) throws {
        guard let stored = plans.plan(id: plan.id), stored.firstDate != plan.firstDate || stored.cycle != plan.cycle else {
            return try plans.save(plan)
        }
        
        let today = stored.cycle == plan.cycle ? nil : AppDependencies.now
        let result = schedule.rescheduled(plan, received: incomes.spends(ofPlan: plan.id), notAfter: today)
        try plans.save(result.plan) { try incomes.stageMove(result.moved) }
        incomes.refresh()
    }
    
    func outcome(for expectation: ExpectedIncome, today: Date) -> ReceiveOutcome {
        let plan = current(expectation.plan) ?? expectation.plan
        return schedule.outcome(for: ExpectedIncome(plan: plan, date: expectation.date), today: today)
    }
    
    func record(_ receipt: Spend) throws {
        let rule = plans.plan(id: receipt.planID)?.goalSplits ?? [:]
        guard !rule.isEmpty else { return try incomes.save(snapshot(receipt)) }
        
        try (goals ?? GoalService(incomes: incomes)).record(snapshot(receipt), rule: rule)
    }
    
    func skip(_ expectation: ExpectedIncome) throws {
        guard var plan = current(expectation.plan) else { return }
        
        plan.skip(expectation.date)
        try plans.update(plan)
    }
    
    func restore(_ expectation: ExpectedIncome) throws {
        guard var plan = current(expectation.plan) else { return }
        
        plan.restore(expectation.date)
        try plans.update(plan)
    }
    
    func togglePause(of id: UUID, today: Date) throws {
        guard var plan = plans.plan(id: id) else { return }
        
        plan.togglePause(today: today)
        try plans.update(plan)
    }
    
    func delete(_ plan: IncomePlan) throws {
        try plans.delete(plan)
    }
    
    private func current(_ plan: IncomePlan) -> IncomePlan? {
        plans.plan(id: plan.id)
    }
}
