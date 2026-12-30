//
//  IncomePlanActions.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class IncomePlanActions: DeletionActions {
    var planToShow: IncomePlan?
    
    let changes: ChangeRunner
    let deletion = DeleteRequest<IncomePlan>()
    
    private let router = AppRouter.shared
    private let service = IncomePlanService(snapshot: MonthTotals().snapshot)
    
    init(changes: ChangeRunner = ChangeRunner()) {
        self.changes = changes
    }
    
    func deleteMessage(for plan: IncomePlan) -> String {
        String(format: L10n("Income.Plan.Delete.message"), plan.name)
    }
    
    func show(_ plan: IncomePlan) {
        planToShow = plan
    }
    
    func edit(_ plan: IncomePlan) {
        router.editIncomePlan(plan)
    }
    
    func save(_ plan: IncomePlan) -> Bool {
        changes.run(.success) { try service.save(plan) }
    }
    
    @discardableResult
    func toggleActivity(of plan: IncomePlan) -> Bool {
        changes.run { try togglePause(of: plan.id, today: AppDependencies.now) }
    }
    
    func togglePause(of id: UUID, today: Date) throws {
        try service.togglePause(of: id, today: today)
    }
    
    func outcome(for expectation: ExpectedIncome, on day: Date? = nil) -> ReceiveOutcome {
        let now = AppDependencies.now
        return service.outcome(for: expectation, today: min(day ?? now, now))
    }
    
    @discardableResult
    func receive(_ expectation: ExpectedIncome, on day: Date? = nil) -> Bool {
        switch outcome(for: expectation, on: day) {
        case .ready(let receipt):
            return changes.run(.success) { try service.record(receipt) }
        case .needsAmount(let draft):
            router.editSpend(draft)
            return false
        }
    }
    
    func openReceipt(_ expectation: ExpectedIncome) {
        switch outcome(for: expectation) {
        case .ready(let receipt), .needsAmount(let receipt): router.editSpend(receipt)
        }
    }
    
    @discardableResult
    func skip(_ expectation: ExpectedIncome) -> Bool {
        changes.run { try service.skip(expectation) }
    }
    
    @discardableResult
    func restore(_ expectation: ExpectedIncome) -> Bool {
        changes.run { try service.restore(expectation) }
    }
    
    @discardableResult
    func delete(_ plan: IncomePlan) -> Bool {
        changes.run { try service.delete(plan) }
    }
}
