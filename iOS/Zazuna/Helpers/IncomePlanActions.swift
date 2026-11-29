//
//  IncomePlanActions.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class IncomePlanActions {
    var planToShow: IncomePlan?
    
    let changes = ChangeRunner()
    let deletion = DeleteRequest<IncomePlan>()
    
    private let router = AppRouter.shared
    private let service = IncomePlanService(snapshot: MonthTotals().snapshot)
    
    func activityTitle(for plan: IncomePlan) -> String {
        plan.isArchived ? L10n("PaymentDetail.markActive") : L10n("PaymentDetail.markInactive")
    }
    
    func deleteMessage(for plan: IncomePlan) -> String {
        String(format: L10n("Income.Plan.Delete.message"), plan.name)
    }
    
    func show(_ plan: IncomePlan) {
        planToShow = plan
    }
    
    func edit(_ plan: IncomePlan) {
        router.incomePlanForm = plan
    }
    
    func save(_ plan: IncomePlan) -> Bool {
        changes.run(.success) { try service.save(plan) }
    }
    
    func toggleActivity(of plan: IncomePlan) {
        changes.run { try service.togglePause(of: plan, today: .now) }
    }
    
    func receive(_ expectation: ExpectedIncome) {
        switch service.outcome(for: expectation, today: .now) {
        case .ready(let receipt): changes.run(.success) { try service.record(receipt) }
        case .needsAmount(let draft): open(draft)
        }
    }
    
    func openReceipt(_ expectation: ExpectedIncome) {
        switch service.outcome(for: expectation, today: .now) {
        case .ready(let receipt), .needsAmount(let receipt): open(receipt)
        }
    }
    
    func skip(_ expectation: ExpectedIncome) {
        changes.run { try service.skip(expectation) }
    }
    
    func restore(_ expectation: ExpectedIncome) {
        changes.run { try service.restore(expectation) }
    }
    
    func requestDelete(_ plan: IncomePlan) {
        deletion.request(plan)
    }
    
    func delete(_ plan: IncomePlan) {
        changes.run { try service.delete(plan) }
    }
    
    private func open(_ draft: Spend) {
        guard !router.isShowingSheet else { return }
        router.spendForm = draft
    }
}
