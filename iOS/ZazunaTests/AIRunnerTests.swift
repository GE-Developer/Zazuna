//
//  AIRunnerTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
@Suite(.timeLimit(.minutes(5)))
struct AIRunnerTests {
    private let request = AIRequest(
        v: AIClient.protocolVersion,
        task: AITask.chat.rawValue,
        callID: "first",
        context: AIContext(language: "en", today: "2026-11-28", categories: []),
        input: AIInput(text: "Coffee")
    )
    
    @Test func aRetryAfterANetworkFailureSendsTheSameBytes() async throws {
        let server = AIServer([.offline, .offline, .words("Paid once")])
        let usage = try Usage.withAI(server)
        let runner = usage.run { AIRunner<AssistantWords>(task: .chat) }
        let results = Recorder<String>()
        let failures = Recorder<AIFailureCode>()
        runner.onResult = { results.append($0.text) }
        runner.onFailure = { failures.append($0.code) }
        
        await send(with: runner, in: usage)
        
        #expect(failures.values == [.offline])
        #expect(runner.alert?.action == .retry)
        
        await retry(runner, in: usage)
        
        #expect(results.values == ["Paid once"])
        #expect(server.calls.map { $0.id } == ["first", "first", "first"])
        #expect(Set(server.calls.map { $0.body }).count == 1)
    }
    
    @Test(arguments: [AIFailureCode.alreadyDone, .expired, .conflict])
    func aRetryAfterAUsedCallIDGetsANewOne(_ code: AIFailureCode) async throws {
        let server = AIServer([.refused(code), .words("New call")])
        let usage = try Usage.withAI(server)
        let runner = usage.run { AIRunner<AssistantWords>(task: .chat) }
        
        await send(with: runner, in: usage)
        await retry(runner, in: usage)
        
        let calls = server.calls
        try #require(calls.count == 2)
        #expect(calls[0].id == "first")
        #expect(calls[1].id != "first")
        #expect(calls[1].id?.isEmpty == false)
        #expect(calls[1].text == "Coffee")
    }
    
    @Test func noPlanChecksThePurchaseAndSendsTheSameBytesAgain() async throws {
        let server = AIServer([.refused(.noPlan, 402), .words("Premium found")])
        let checks = Recorder<Bool>()
        let usage = try Usage.withAI(server) { checks.append(true) }
        let runner = usage.run { AIRunner<AssistantWords>(task: .chat) }
        let results = Recorder<String>()
        runner.onResult = { results.append($0.text) }
        
        await send(with: runner, in: usage)
        
        #expect(results.values == ["Premium found"])
        #expect(checks.values.count == 1)
        #expect(server.calls.map { $0.id } == ["first", "first"])
        #expect(runner.alert == nil)
        #expect(runner.paywall == nil)
    }
    
    @Test func noPlanAfterTheCheckEndsWithOneMoreCallOnly() async throws {
        let server = AIServer([.refused(.noPlan, 402), .refused(.noPlan, 402), .words("Too late")])
        let checks = Recorder<Bool>()
        let usage = try Usage.withAI(server) { checks.append(true) }
        let runner = usage.run { AIRunner<AssistantWords>(task: .chat) }
        let failures = Recorder<AIFailureCode>()
        runner.onFailure = { failures.append($0.code) }
        
        await send(with: runner, in: usage)
        
        #expect(failures.values == [.noPlan])
        #expect(checks.values.count == 1)
        #expect(server.calls.count == 2)
    }
    
    @Test func aStoppedRequestGivesNoResultWhenItsAnswerComes() async throws {
        let gate = Gate()
        let server = AIServer([.held(gate, .words("Late")), .words("Fresh")])
        let usage = try Usage.withAI(server)
        let runner = usage.run { AIRunner<AssistantWords>(task: .chat) }
        let results = Recorder<String>()
        runner.onResult = { results.append($0.text) }
        
        begin(runner, in: usage)
        await gate.waitUntilReached()
        usage.run { runner.cancel() }
        
        #expect(!runner.isReading)
        #expect(runner.alert == nil)
        
        gate.open()
        await send(with: runner, in: usage)
        
        #expect(results.values == ["Fresh"])
    }
    
    @Test func aUsedUpDayStopsTheNextStart() async throws {
        let server = AIServer([.refused(.limit, 429)], quota: quota(chat: 5))
        let usage = try Usage.withAI(server)
        let runner = usage.run { AIRunner<AssistantWords>(task: .chat) }
        
        await send(with: runner, in: usage)
        await until { usage.ai.quota != nil }
        
        #expect(server.calls.count == 1)
        #expect(!usage.run { runner.canStart(afterConsent: {}) })
        #expect(runner.alert?.title == L10n("AI.limit.title"))
    }
    
    @Test func nothingIsSentBeforeThePermission() async throws {
        let server = AIServer([.words("Read")], quota: quota(chat: 0, hasConsent: false))
        let saved = Recorder<Bool>()
        let allowed = quota(chat: 0)
        let usage = try Usage.withAI(server, saveConsent: {
            saved.append($0)
            server.answerQuota(with: allowed)
        })
        let runner = usage.run { AIRunner<AssistantWords>(task: .chat) }
        let starts = Recorder<Bool>()
        await until { usage.ai.quota != nil }
        
        #expect(!usage.run { runner.canStart(afterConsent: { starts.append(true) }) })
        #expect(runner.consent.isPresented)
        #expect(runner.alert == nil)
        
        runner.consent.isPresented = false
        runner.consent.closed()
        
        #expect(starts.values.isEmpty)
        #expect(saved.values.isEmpty)
        
        #expect(!usage.run { runner.canStart(afterConsent: { starts.append(true) }) })
        await usage.run { await runner.consent.allow() }
        
        #expect(!runner.consent.isPresented)
        #expect(starts.values.isEmpty)
        
        runner.consent.closed()
        
        #expect(starts.values == [true])
        #expect(saved.values == [true])
        #expect(server.calls.isEmpty)
        #expect(usage.run { runner.canStart(afterConsent: {}) })
    }
    
    @Test func aPermissionThatWasNotSavedKeepsTheQuestionOpen() async throws {
        let server = AIServer(quota: quota(chat: 0, hasConsent: false))
        let usage = try Usage.withAI(server, saveConsent: { _ in throw URLError(.timedOut) })
        let runner = usage.run { AIRunner<AssistantWords>(task: .chat) }
        await until { usage.ai.quota != nil }
        
        #expect(!usage.run { runner.canStart(afterConsent: {}) })
        await usage.run { await runner.consent.allow() }
        
        #expect(runner.consent.isPresented)
        #expect(runner.consent.errorMessage != nil)
        #expect(!usage.ai.hasConsent)
    }
    
    @Test func aServerThatMissesThePermissionGetsTheSameBytesAfterIt() async throws {
        let server = AIServer([.refused(.consentRequired, 403), .words("Allowed")])
        let usage = try Usage.withAI(server)
        let runner = usage.run { AIRunner<AssistantWords>(task: .chat) }
        let results = Recorder<String>()
        runner.onResult = { results.append($0.text) }
        
        await send(with: runner, in: usage)
        
        #expect(runner.consent.isPresented)
        #expect(runner.alert == nil)
        
        await usage.run { await runner.consent.allow() }
        usage.run { runner.consent.closed() }
        await until { !runner.isReading }
        
        #expect(results.values == ["Allowed"])
        #expect(server.calls.map { $0.id } == ["first", "first"])
        #expect(Set(server.calls.map { $0.body }).count == 1)
    }
    
    @Test func aWithdrawnPermissionIsAskedForAgain() async throws {
        let server = AIServer(quota: quota(chat: 0))
        let saved = Recorder<Bool>()
        let closed = quota(chat: 0, hasConsent: false)
        let usage = try Usage.withAI(server, saveConsent: {
            saved.append($0)
            server.answerQuota(with: closed)
        })
        usage.run { usage.ai.refreshQuota() }
        await until { usage.ai.quota != nil }
        
        #expect(usage.ai.hasConsent)
        
        try await usage.run { try await usage.ai.setConsent(false) }
        
        #expect(saved.values == [false])
        #expect(!usage.ai.hasConsent)
        #expect(usage.ai.assistantAvailability == .needsConsent)
    }
    
    @Test func signingOutDropsTheLimitsThatAreOnTheirWay() async throws {
        let gate = Gate()
        let server = AIServer([.words("Next")], quota: .held(gate, quota(chat: 3)))
        let usage = try Usage.withAI(server)
        
        usage.run { usage.ai.refreshQuota() }
        await gate.waitUntilReached()
        usage.ai.reset()
        gate.open()
        _ = try await usage.run { try await usage.ai.send(Data(#"{"task":"chat"}"#.utf8), as: AssistantWords.self, refreshesQuota: false) }
        
        #expect(usage.ai.quota == nil)
    }
    
    // MARK: - Helpers
    
    private func begin(_ runner: AIRunner<AssistantWords>, in usage: Usage) {
        usage.run {
            runner.start { run in
                await runner.send(request, run: run)
            }
        }
    }
    
    private func send(with runner: AIRunner<AssistantWords>, in usage: Usage) async {
        begin(runner, in: usage)
        await until { !runner.isReading }
    }
    
    private func retry(_ runner: AIRunner<AssistantWords>, in usage: Usage) async {
        usage.run { runner.retry() }
        await until { !runner.isReading }
    }
    
    private func quota(chat used: Int, hasConsent: Bool = true) -> AIServer.Reply {
        .json(200, #"""
        {"ok":true,"quota":{"plan":"ultra","enabled":true,"consent":\#(hasConsent),"tasks":["chat","chat_answer"],
         "chat":{"used":\#(used),"limit":5,"resets_at":"2026-11-29T00:00:00+00:00"},
         "import":{"used":1,"limit":5,"resets_at":"2026-12-01T00:00:00+00:00"},
         "money":{"available":true,"resets_at":"2026-12-01T00:00:00+00:00"}}}
        """#)
    }
}
