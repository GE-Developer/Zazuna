//
//  AssistantFlowTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct AssistantFlowTests {
    private var waiting: AssistantTurnState {
        AssistantTurnState(planCallID: "plan", planBody: Data("plan".utf8), startedAt: sentAt, maps: ContextMaps())
    }
    
    private let sentAt = Fixture.moment("2026-12-15", 15)
    
    // MARK: - Steps
    
    @Test func everyReadAsksForAStep() {
        let pause = AssistantOp(kind: .act, type: "subscription", action: .pause)
        
        for kind in [OpKind.search, .review, .show] {
            #expect(AssistantFlow.needsStep(AssistantPlan(ops: [AssistantOp(kind: kind)])))
            #expect(AssistantFlow.needsStep(AssistantPlan(ops: [pause, AssistantOp(kind: kind)])))
        }
        for kind in [OpKind.add, .edit, .act, .delete, .open] {
            #expect(!AssistantFlow.needsStep(AssistantPlan(ops: [AssistantOp(kind: kind)])))
        }
        #expect(!AssistantFlow.needsStep(AssistantPlan(text: "Hello!")))
    }
    
    @Test func wordsAreMissedOnlyWhereTheCardsCannotSpeakForThemselves() {
        let missed = [
            AssistantOp(kind: .review), AssistantOp(kind: .search, intent: .explain), AssistantOp(kind: .search, intent: .compare),
            AssistantOp(kind: .show, intent: .explain, type: "goals")
        ]
        let quiet = [
            AssistantOp(kind: .search, intent: .total), AssistantOp(kind: .search, intent: .find), AssistantOp(kind: .show, intent: .list, type: "goals"),
            AssistantOp(kind: .act, intent: .explain, type: "goal", action: .complete)
        ]
        
        #expect(missed.allSatisfy { AssistantFlow.needsWords(AssistantPlan(ops: [$0])) })
        #expect(!quiet.contains { AssistantFlow.needsWords(AssistantPlan(ops: [$0])) })
        #expect(AssistantFlow.needsWords(AssistantPlan(ops: quiet + [missed[1]])))
        #expect(AssistantFlow.isReview(AssistantPlan(ops: [quiet[0], AssistantOp(kind: .review, month: "2026-11")])))
        #expect(!AssistantFlow.isReview(AssistantPlan(ops: quiet)))
    }
    
    @Test func aTurnMakesAtMostTwoModelCalls() {
        let withWords = walk(.planning, [.planArrived, .toolsDone(needsStep: true), .planArrived, .toolsDone(needsStep: true)])
        let cardsOnly = walk(.planning, [.planArrived, .toolsDone(needsStep: false)])
        
        #expect(withWords == [.searching, .stepping, .stepping, .stepping])
        #expect(cardsOnly == [.searching, .done])
        #expect(walk(.done, [.planArrived, .toolsDone(needsStep: true), .stopped]) == [.done, .done, .done])
    }
    
    @Test func stopsAndNewerQuestions() {
        #expect(AssistantFlow.next(.planFailed, on: .planArrived) == .planFailed)
        #expect(AssistantFlow.next(.planning, on: .stopped) == .stopped)
        #expect(AssistantFlow.next(.searching, on: .stopped) == .stopped)
        #expect(AssistantFlow.next(.stepping, on: .stopped) == .stopped)
        #expect(AssistantFlow.next(.planFailed, on: .newerQuestion) == .notAnswered)
        #expect(AssistantFlow.next(.stopped, on: .newerQuestion) == .notAnswered)
        #expect(AssistantFlow.next(.stepFailed, on: .newerQuestion) == .stepFailed)
        #expect(AssistantFlow.next(.notAnswered, on: .retried(waiting)) == .notAnswered)
    }
    
    @Test func retriesResumeWhereTheStateStopped() {
        var planned = waiting
        planned.plan = AssistantPlan(ops: [AssistantOp(kind: .search)])
        var stepped = planned
        stepped.stepBody = Data("step".utf8)
        
        #expect(AssistantFlow.resumePhase(of: waiting) == .planning)
        #expect(AssistantFlow.resumePhase(of: planned) == .searching)
        #expect(AssistantFlow.resumePhase(of: stepped) == .stepping)
        #expect(AssistantFlow.next(.planFailed, on: .retried(waiting)) == .planning)
        #expect(AssistantFlow.next(.stopped, on: .retried(planned)) == .searching)
        #expect(AssistantFlow.next(.stepFailed, on: .retried(stepped)) == .stepping)
        #expect(AssistantFlow.next(.done, on: .retried(stepped)) == .done)
    }
    
    @Test func wordsLandOnlyOnCardsThatDidNotChange() {
        let card = UUID()
        let other = UUID()
        let described = [DescribedCard(id: card, edition: 0), DescribedCard(id: other, edition: 2)]
        
        #expect(AssistantFlow.acceptsWords(described, current: [card: 0, other: 2]))
        #expect(!AssistantFlow.acceptsWords(described, current: [card: 1, other: 2]))
        #expect(!AssistantFlow.acceptsWords(described, current: [other: 2]))
    }
    
    @Test func aNewCallIDOnlyAfterTheServerSaysSoOrTenMinutes() {
        let soon = sentAt.addingTimeInterval(9 * 60)
        let late = sentAt.addingTimeInterval(10 * 60 + 1)
        
        for code in [AIFailureCode.alreadyDone, .expired, .conflict] {
            #expect(AssistantFlow.needsNewCallID(after: code, sentAt: sentAt, now: soon))
        }
        for code in [AIFailureCode.offline, .timedOut, .server, .noPlan, .limit] {
            #expect(!AssistantFlow.needsNewCallID(after: code, sentAt: sentAt, now: soon))
        }
        #expect(!AssistantFlow.needsNewCallID(after: nil, sentAt: sentAt, now: soon))
        #expect(AssistantFlow.needsNewCallID(after: nil, sentAt: sentAt, now: late))
    }
    
    // MARK: - Helpers
    
    private func walk(_ start: AssistantTurnPhase, _ events: [AssistantTurnEvent]) -> [AssistantTurnPhase] {
        var phase = start
        return events.map { event in
            phase = AssistantFlow.next(phase, on: event)
            return phase
        }
    }
}
