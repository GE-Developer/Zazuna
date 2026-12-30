//
//  ActState.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum ActState: Sendable {
    case open
    case settled
    case missing
    
    static func of(
        _ ref: TargetRef,
        action: ActKind,
        payment: Payment?,
        plan: IncomePlan?,
        goal: Goal?,
        received: [Spend],
        amount: Decimal?,
        code: String?,
        calendar: Calendar
    ) -> ActState {
        switch (action, ref) {
        case (.pause, .payment), (.resume, .payment):
            return toggled(payment?.isArchived, asked: action == .pause)
        case (.pause, .plan), (.resume, .plan):
            return toggled(plan?.isArchived, asked: action == .pause)
        case (.complete, .goal), (.reopen, .goal):
            return toggled(goal?.isCompleted, asked: action == .complete)
        case (.markPaid, .charge(_, let day)):
            return toggled(payment.map { isPaid($0, on: day, amount: amount, code: code) }, asked: true)
        case (.receive, .expected(_, let day)), (.skip, .expected(_, let day)):
            let isReceived = received.contains { AssistantSelector.planDay(of: $0, calendar: calendar) == day }
            return toggled(plan.map { isReceived || $0.skippedDays.contains(day) }, asked: true)
        case (.unskip, .expected(_, let day)):
            return toggled(plan?.skippedDays.contains(day), asked: false)
        default:
            return .missing
        }
    }
    
    static func recordID(of ref: TargetRef) -> UUID? {
        switch ref {
        case .charge(let id, _), .expected(let id, _): id
        default: AssistantSelector.itemID(of: ref)
        }
    }
    
    private static func toggled(_ value: Bool?, asked: Bool) -> ActState {
        guard let value else { return .missing }
        return value == asked ? .settled : .open
    }
    
    private static func isPaid(_ payment: Payment, on day: String, amount: Decimal?, code: String?) -> Bool {
        guard let paid = payment.paidAmounts[day] else { return false }
        return amount.map { $0 == paid && (code ?? payment.currencyCode) == payment.currencyCode } ?? true
    }
}
