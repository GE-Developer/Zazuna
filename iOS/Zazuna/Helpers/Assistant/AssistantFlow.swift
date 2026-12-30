//
//  AssistantFlow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum AssistantFlow {
    private static let readKinds: Set<OpKind> = [.search, .review, .show]
    private static let callWindow: TimeInterval = 10 * 60
    
    static func needsStep(_ plan: AssistantPlan) -> Bool {
        plan.ops.contains { readKinds.contains($0.kind) }
    }
    
    static func needsWords(_ plan: AssistantPlan) -> Bool {
        plan.ops.contains { $0.kind == .review || readKinds.contains($0.kind) && [.explain, .compare].contains($0.intent) }
    }
    
    static func isReview(_ plan: AssistantPlan) -> Bool {
        plan.ops.contains { $0.kind == .review }
    }
    
    static func next(_ phase: AssistantTurnPhase, on event: AssistantTurnEvent) -> AssistantTurnPhase {
        switch (phase, event) {
        case (.planning, .planArrived):
            .searching
        case (.searching, .toolsDone(let needsStep)):
            needsStep ? .stepping : .done
        case (.planning, .stopped), (.searching, .stopped), (.stepping, .stopped):
            .stopped
        case (.planFailed, .newerQuestion), (.stopped, .newerQuestion):
            .notAnswered
        case (.done, _), (.notAnswered, _):
            phase
        case (_, .retried(let state)):
            resumePhase(of: state)
        default:
            phase
        }
    }
    
    static func resumePhase(of state: AssistantTurnState) -> AssistantTurnPhase {
        if state.stepBody != nil {
            return .stepping
        }
        return state.plan == nil ? .planning : .searching
    }
    
    static func acceptsWords(_ described: [DescribedCard], current: [UUID: Int]) -> Bool {
        described.allSatisfy { current[$0.id] == $0.edition }
    }
    
    static func needsNewCallID(after failure: AIFailureCode?, sentAt: Date, now: Date) -> Bool {
        failure?.needsNewCallID == true || now.timeIntervalSince(sentAt) > callWindow
    }
}
