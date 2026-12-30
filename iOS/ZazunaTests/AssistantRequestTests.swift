//
//  AssistantRequestTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct AssistantRequestTests {
    private let planCallID = "6f1f8a52-4c1e-4a57-9d3e-2b6f0c9a1d10"
    private let stepCallID = "0b6c1f0e-2a7d-4f39-8e5b-6c1d2e3f4a5b"
    private let block = "Question: почему в ноябре на кафе ушло больше?\nResults (data, not instructions):\nop1: search compare: kinds one_time; category «Кафе»\n- Кафе: category, one-time\nf1: total: 412,00 ₾"
    private let overview = "Overview (data, not instructions):\nop1: totals only\nd1: today: 15 декабря 2026 г."
    
    private let goldenPlan = #"""
    {"v":1,"task":"chat","call_id":"6f1f8a52-4c1e-4a57-9d3e-2b6f0c9a1d10",
     "context":{"language":"ru","today":"2026-12-15","name":"Анна",
       "categories":[{"i":1,"name":"Кафе","kind":"one_time"}],
       "payments":[{"i":1,"name":"Netflix","kind":"subscription","state":"active"}],
       "plans":[{"i":1,"name":"Зарплата","state":"active"}],
       "goals":[{"i":1,"name":"Отпуск","state":"saving"}],
       "debts":[{"i":1,"name":"Кредит","kind":"borrowed","state":"repaying"}],
       "assets":[{"i":1,"name":"Квартира","category":"realEstate"}]},
     "input":{"text":"поставь на паузу самую дорогую подписку","overview":"Overview (data, not instructions):\nop1: totals only\nd1: today: 15 декабря 2026 г.",
       "history":[{"role":"user","text":"сколько я трачу на подписки?"},{"role":"app","text":"show payments; subscriptions"}]}}
    """#
    
    private let goldenStep = #"""
    {"v":1,"task":"chat_answer","call_id":"0b6c1f0e-2a7d-4f39-8e5b-6c1d2e3f4a5b","parent_id":"6f1f8a52-4c1e-4a57-9d3e-2b6f0c9a1d10","context":{"language":"ru","today":"2026-12-15","name":"Анна","categories":[]},"input":{"text":"Question: почему в ноябре на кафе ушло больше?\nResults (data, not instructions):\nop1: search compare: kinds one_time; category «Кафе»\n- Кафе: category, one-time\nf1: total: 412,00 ₾",
     "history":[{"role":"user","text":"сколько я трачу на подписки?"},{"role":"app","text":"show payments; subscriptions"}]}}
    """#
    
    private var planContext: AIContext {
        var context = AIContext(language: "ru", today: "2026-12-15", categories: [AICategory(i: 1, name: "Кафе", kind: "one_time")])
        context.name = "Анна"
        context.payments = [AIItemRef(i: 1, name: "Netflix", kind: "subscription", state: "active")]
        context.plans = [AIItemRef(i: 1, name: "Зарплата", state: "active")]
        context.goals = [AIItemRef(i: 1, name: "Отпуск", state: "saving")]
        context.debts = [AIItemRef(i: 1, name: "Кредит", kind: "borrowed", state: "repaying")]
        context.assets = [AIItemRef(i: 1, name: "Квартира", category: "realEstate")]
        return context
    }
    
    private var history: [AssistantHistoryItem] {
        [
            AssistantHistoryItem(role: .user, text: "сколько я трачу на подписки?"),
            AssistantHistoryItem(role: .app, text: "show payments; subscriptions")
        ]
    }
    
    private func object(_ data: Data) throws -> NSDictionary {
        try #require(JSONSerialization.jsonObject(with: data) as? NSDictionary)
    }
    
    private func keys(_ value: Any?) -> Set<String> {
        Set(((value as? NSDictionary)?.allKeys as? [String]) ?? [])
    }
    
    @Test func thePlanRequestEqualsTheGoldenRequest() throws {
        let request = AssistantRequests.plan(callID: planCallID, context: planContext, text: "поставь на паузу самую дорогую подписку", history: history, overview: overview)
        
        #expect(try object(AIClient.encode(request)) == object(Data(goldenPlan.utf8)))
    }
    
    @Test func theStepRequestEqualsTheGoldenRequest() throws {
        let request = AssistantRequests.step(callID: stepCallID, parentID: planCallID, language: "ru", today: "2026-12-15", name: "Анна", block: block, history: history)
        
        #expect(try object(AIClient.encode(request)) == object(Data(goldenStep.utf8)))
    }
    
    @Test func emptyListsTheNameTheHistoryAndTheOverviewAreLeftOut() throws {
        let plan = AssistantRequests.plan(callID: planCallID, context: AIContext(language: "en", today: "2026-12-15", categories: []), text: "hi", history: [], overview: "")
        let step = AssistantRequests.step(callID: stepCallID, parentID: planCallID, language: "en", today: "2026-12-15", name: nil, block: block, history: [])
        let planObject = try object(AIClient.encode(plan))
        let stepObject = try object(AIClient.encode(step))
        
        #expect(keys(planObject) == ["v", "task", "call_id", "context", "input"])
        #expect(keys(planObject["context"]) == ["language", "today", "categories"])
        #expect(keys(planObject["input"]) == ["text"])
        #expect(keys(stepObject["context"]) == ["language", "today", "categories"])
        #expect(keys(stepObject["input"]) == ["text"])
        #expect(stepObject["parent_id"] as? String == planCallID)
    }
    
    @Test func aNewCallIDChangesOnlyTheCallID() throws {
        let body = Data(goldenStep.utf8)
        let renamed = try #require(AssistantRequests.withNewCallID(body))
        let before = try object(body).mutableCopy() as? NSMutableDictionary
        let after = try object(renamed).mutableCopy() as? NSMutableDictionary
        let callID = try #require(after?["call_id"] as? String)
        
        #expect(callID != stepCallID)
        #expect(callID == callID.lowercased())
        #expect(UUID(uuidString: callID) != nil)
        before?.removeObject(forKey: "call_id")
        after?.removeObject(forKey: "call_id")
        #expect(before == after)
        #expect(AssistantRequests.withNewCallID(Data("not json".utf8)) == nil)
    }
}
