//
//  AssistantManagerTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
@Suite(.timeLimit(.minutes(5)))
struct AssistantManagerTests {
    private let hello = "Hello!"
    private let explained = "Food costs the most"
    private let offer = "Shall I look at October too?"
    private let total = #"{"op":"search","intent":"total"}"#
    private let withdrawal = #"{"op":"add","records":[{"type":"goal_withdrawal","amount":"50"}]}"#
    
    // MARK: - Talk
    
    @Test func talkIsTheWholeAnswer() async throws {
        let (usage, manager, server) = try made([.greeting])
        let chat = try seen(manager, in: usage)
        
        try await ask("Hello", in: chat, manager, usage)
        let said = try await usage.chats.loadMessages(of: chat).last
        
        #expect(server.calls.map { $0.task } == ["chat"])
        #expect(try await lines(of: chat, in: usage) == ["Hello", hello])
        #expect(manager.turn?.phase == .done)
        #expect(manager.lastArrival?.messageID == said?.id)
    }
    
    @Test func talkCitesTheOverview() async throws {
        let (usage, manager, server) = try made([.plan(text: "It is {d411}, {f99}.")])
        let chat = try seen(manager, in: usage)
        
        try await ask("How are things?", in: chat, manager, usage)
        
        guard case .answer(let answer)? = try await usage.chats.loadMessages(of: chat).last?.payload else {
            Issue.record("Talk is an answer")
            return
        }
        #expect(answer.values == ["d411": .day("2026-11-28")])
        #expect(server.calls.first?.overview?.hasPrefix("Overview (data, not instructions):\n") == true)
    }
    
    @Test(arguments: [AIServer.Reply.plan(), .plan(#"{"op":"delete","type":"settings"}"#), .plan(text: " ")])
    func anEmptyPlanIsNotUnderstood(_ reply: AIServer.Reply) async throws {
        let (usage, manager, _) = try made([reply])
        let chat = try seen(manager, in: usage)
        
        try await ask("Hm", in: chat, manager, usage)
        
        #expect(try await lines(of: chat, in: usage) == ["Hm", "unclear"])
        #expect(manager.turn?.phase == .done)
    }
    
    // MARK: - The text of the plan
    
    @Test func theTextOfThePlanFollowsTheWords() async throws {
        let (usage, manager, _) = try made([.plan(total, text: offer), .words(explained)])
        let chat = try seen(manager, in: usage)
        
        try await ask("Food?", in: chat, manager, usage)
        
        #expect(try await lines(of: chat, in: usage) == ["Food?", "search", explained + "\n" + offer])
    }
    
    @Test func theTextOfThePlanStandsAloneWithoutWords() async throws {
        let (usage, manager, _) = try made([.plan(total, text: offer), .words("")])
        let chat = try seen(manager, in: usage)
        
        try await ask("Food?", in: chat, manager, usage)
        
        #expect(try await lines(of: chat, in: usage) == ["Food?", "search", offer])
        #expect(manager.turn?.phase == .done)
    }
    
    @Test func theTextOfThePlanIsNotRepeatedAfterARetry() async throws {
        let (usage, manager, _) = try made([.plan(#"{"op":"search","intent":"explain"}"#, text: offer), .refused(.alreadyDone), .words(explained)])
        let chat = try seen(manager, in: usage)
        
        let question = try await ask("Food?", in: chat, manager, usage)
        
        #expect(manager.turn?.phase == .stepFailed)
        #expect(try await lines(of: chat, in: usage) == ["Food?", "search", offer])
        
        await retry(question, manager, usage)
        
        #expect(try await lines(of: chat, in: usage) == ["Food?", "search", offer, explained])
    }
    
    @Test func theTextOfThePlanGoesUnderAWriteCardWithoutASecondCall() async throws {
        let add = #"{"op":"add","records":[{"type":"spend","title":"Taxi","amount":"15"}]}"#
        let (usage, manager, server) = try made([.plan(add, text: offer)])
        let chat = try seen(manager, in: usage)
        
        try await ask("Taxi 15", in: chat, manager, usage)
        
        #expect(server.calls.map { $0.task } == ["chat"])
        #expect(try await lines(of: chat, in: usage) == ["Taxi 15", "drafts", offer])
    }
    
    // MARK: - Quiet finish and limits
    
    @Test func aFailedAnswerEndsQuietlyWhenTheCardSaysEnough() async throws {
        let (usage, manager, _) = try made([.plan(total), .refused(.aiFailed, 502), .refused(.aiFailed, 502)])
        let chat = try seen(manager, in: usage)
        
        try await ask("Food?", in: chat, manager, usage)
        
        #expect(manager.turn?.phase == .done)
        #expect(try await lines(of: chat, in: usage) == ["Food?", "search"])
        #expect(usage.chats.turns(of: chat).isEmpty)
    }
    
    @Test func cardsThatDoNotFitAreNamed() async throws {
        let debts = #"{"op":"show","type":"debts"}"#
        let (usage, manager, _) = try made([.plan(debts, debts, debts, debts, debts), .words(explained)])
        let chat = try seen(manager, in: usage)
        _ = try usage.debt("Loan", 10_000)
        _ = try usage.debt("Mike", 500, kind: .lent)
        
        try await ask("Debts?", in: chat, manager, usage)
        
        let shown = try await lines(of: chat, in: usage)
        #expect(shown.first == "Debts?")
        #expect(shown.dropFirst().prefix(8).allSatisfy { $0 == "show" })
        #expect(shown.suffix(2) == ["partial", explained])
        #expect(shown.count == 11)
        #expect(try await leftOut(of: chat, in: usage) == [2])
    }
    
    @Test func whatThePlanLostIsNamedWithTheRest() async throws {
        let add = #"{"op":"add","records":[{"type":"spend","title":"Taxi","amount":"15"}]}"#
        let (usage, manager, _) = try made([.plan(add, #"{"op":"delete","type":"settings"}"#, #"{"op":"dance"}"#)])
        let chat = try seen(manager, in: usage)
        
        try await ask("Taxi 15 and dance", in: chat, manager, usage)
        
        #expect(try await lines(of: chat, in: usage) == ["Taxi 15 and dance", "drafts", "partial"])
        #expect(try await leftOut(of: chat, in: usage) == [2])
    }
    
    @Test func aRecordThatCouldNotBeMadeIsNamedUnderTheReport() async throws {
        let (usage, manager, _) = try made([.plan(total, withdrawal), .words(explained)])
        let chat = try seen(manager, in: usage)
        
        try await ask("Food? And take 50 out", in: chat, manager, usage)
        
        #expect(try await lines(of: chat, in: usage) == ["Food? And take 50 out", "search", "partial", explained])
        #expect(try await leftOut(of: chat, in: usage) == [1])
    }
    
    @Test func aLoneRecordThatCouldNotBeMadeIsNotAFailure() async throws {
        let (usage, manager, _) = try made([.plan(withdrawal), .plan(withdrawal, text: offer)])
        let chat = try seen(manager, in: usage)
        
        try await ask("Take 50 out", in: chat, manager, usage)
        
        #expect(try await lines(of: chat, in: usage) == ["Take 50 out", "unclear"])
        #expect(manager.turn?.phase == .done)
        
        try await ask("Take it out", in: chat, manager, usage)
        
        #expect(try await lines(of: chat, in: usage) == ["Take 50 out", "unclear", "Take it out", offer])
        #expect(manager.turn?.phase == .done)
    }
    
    @Test func editsThatDoNotFitAreNamed() async throws {
        let edit = #"{"op":"edit","type":"spend","all":true,"words":["Taxi"],"fields":{"amount":"20"}}"#
        let (usage, manager, _) = try made([.plan(edit)])
        let chat = try seen(manager, in: usage)
        for amount in 1...6 {
            _ = try usage.spend(Decimal(amount), on: "2026-11-21", note: "Taxi")
        }
        
        try await ask("Taxi is 20", in: chat, manager, usage)
        
        #expect(try await lines(of: chat, in: usage) == ["Taxi is 20", "other", "other", "other", "other", "other", "partial"])
        #expect(try await leftOut(of: chat, in: usage) == [1])
    }
    
    // MARK: - Corrections
    
    @Test func aCorrectionTakesThePlaceOfTheCardBefore() async throws {
        let both = #"{"op":"add","records":[{"type":"spend","title":"Coffee","amount":"5"},{"type":"spend","title":"Taxi","amount":"10"}]}"#
        let taxi = #"{"op":"add","replace":true,"records":[{"type":"spend","title":"Taxi","amount":"15"}]}"#
        let (usage, manager, _) = try made([.plan(both), .plan(taxi)])
        let chat = try seen(manager, in: usage)
        
        try await ask("Coffee 5, taxi 10", in: chat, manager, usage)
        try await ask("No, 15", in: chat, manager, usage)
        
        #expect(try await lines(of: chat, in: usage) == ["Coffee 5, taxi 10", "No, 15", "drafts"])
        guard case .drafts(let card)? = try await usage.chats.loadMessages(of: chat).last?.payload else {
            Issue.record("A correction is a card of drafts")
            return
        }
        #expect(card.drafts.map(\.title) == ["Coffee", "Taxi"])
        #expect(card.drafts.map(\.amount) == [5, 15])
    }
    
    @Test func aCorrectionFindsItsCardBehindTheLastOne() async throws {
        let coffee = #"{"op":"add","records":[{"type":"spend","title":"Coffee","amount":"5"}]}"#
        let taxi = #"{"op":"add","records":[{"type":"spend","title":"Taxi","amount":"10"}]}"#
        let corrected = #"{"op":"add","replace":true,"records":[{"type":"spend","title":"Coffee","amount":"6"}]}"#
        let (usage, manager, _) = try made([.plan(coffee), .plan(taxi), .plan(corrected)])
        let chat = try seen(manager, in: usage)
        
        try await ask("Coffee 5", in: chat, manager, usage)
        try await ask("Taxi 10", in: chat, manager, usage)
        try await ask("The coffee was 6", in: chat, manager, usage)
        
        #expect(try await lines(of: chat, in: usage) == ["Coffee 5", "Taxi 10", "drafts", "The coffee was 6", "drafts"])
        let drafts = try await usage.chats.loadMessages(of: chat).flatMap { message -> [DraftPayload] in
            guard case .drafts(let card) = message.payload else { return [] }
            return card.drafts
        }
        #expect(drafts.map(\.title) == ["Taxi", "Coffee"])
        #expect(drafts.map(\.amount) == [10, 6])
    }
    
    @Test func aCorrectionReplacesTheCardEvenWhenAnotherRecordIsLeftOut() async throws {
        let taxi = #"{"op":"add","records":[{"type":"spend","title":"Taxi","amount":"10"}]}"#
        let corrected = #"{"op":"add","replace":true,"records":[{"type":"spend","title":"Taxi","amount":"15"}]}"#
        let (usage, manager, _) = try made([.plan(taxi), .plan(corrected, withdrawal)])
        let chat = try seen(manager, in: usage)
        
        try await ask("Taxi 10", in: chat, manager, usage)
        try await ask("No, 15, and take 50 out", in: chat, manager, usage)
        
        #expect(try await lines(of: chat, in: usage) == ["Taxi 10", "No, 15, and take 50 out", "drafts", "partial"])
        #expect(try await leftOut(of: chat, in: usage) == [1])
    }
    
    // MARK: - Two calls
    
    @Test func anExplainedQuestionIsAPlanACardAndWords() async throws {
        let (usage, manager, server) = try made([.search, .words(explained)])
        let chat = try seen(manager, in: usage)
        
        try await ask("Food?", in: chat, manager, usage)
        
        let calls = server.calls
        try #require(calls.count == 2)
        #expect(calls.map { $0.task } == ["chat", "chat_answer"])
        #expect(calls[0].text == "Food?")
        #expect(calls[1].parentID == calls[0].id)
        #expect(calls[1].text.contains("\nResults (data, not instructions):\n") == true)
        #expect(try await lines(of: chat, in: usage) == ["Food?", "search", explained])
        #expect(usage.chats.turns(of: chat).isEmpty)
        #expect(manager.lastArrival?.chatID == chat)
    }
    
    @Test func anAnswerOfPointsAloneIsKeptAndAnEmptyOneFails() async throws {
        let points = AIServer.Reply.result(#"{"text":"","points":[{"kind":"category","title":"Food","text":"It costs the most"}]}"#)
        let (usage, manager, _) = try made([.search, points, .search, .words("")])
        let chat = try seen(manager, in: usage)
        
        try await ask("Food?", in: chat, manager, usage)
        
        #expect(manager.turn?.phase == .done)
        guard case .answer(let answer)? = try await usage.chats.loadMessages(of: chat).last?.payload else {
            Issue.record("The points are an answer")
            return
        }
        #expect(answer.points == [AssistantPoint(kind: .category, title: "Food", text: "It costs the most")])
        
        try await ask("Food again?", in: chat, manager, usage)
        
        #expect(manager.turn?.phase == .stepFailed)
    }
    
    // MARK: - Repeats
    
    @Test func aRepeatAfterANetworkFailureSendsTheSamePlan() async throws {
        let (usage, manager, server) = try made([.offline, .offline, .greeting])
        let chat = try seen(manager, in: usage)
        
        let question = try await ask("Hello", in: chat, manager, usage)
        
        #expect(manager.turn?.phase == .planFailed)
        #expect(usage.chats.turn(id: question)?.state.failure == .offline)
        
        await retry(question, manager, usage)
        
        #expect(server.calls.count == 3)
        #expect(Set(server.calls.map { $0.body }).count == 1)
        #expect(try await lines(of: chat, in: usage) == ["Hello", hello])
    }
    
    @Test(arguments: [AIFailureCode.alreadyDone, .expired, .conflict])
    func aRepeatOfAPlanThatIsOverIsANewCall(_ code: AIFailureCode) async throws {
        let (usage, manager, server) = try made([.refused(code), .greeting])
        let chat = try seen(manager, in: usage)
        
        let question = try await ask("Hello", in: chat, manager, usage)
        await retry(question, manager, usage)
        
        let calls = server.calls
        try #require(calls.count == 2)
        #expect(calls[0].id != calls[1].id)
        #expect(calls.map { $0.text } == ["Hello", "Hello"])
        #expect(try await lines(of: chat, in: usage) == ["Hello", hello])
    }
    
    @Test func aRepeatOfTheAnswerDoesNotPayForThePlanAgain() async throws {
        let (usage, manager, server) = try made([.search, .refused(.aiFailed, 502), .refused(.aiFailed, 502), .words(explained)])
        let chat = try seen(manager, in: usage)
        
        let question = try await ask("Food?", in: chat, manager, usage)
        
        #expect(manager.turn?.phase == .stepFailed)
        
        await retry(question, manager, usage)
        
        let calls = server.calls
        #expect(calls.map { $0.task } == ["chat", "chat_answer", "chat_answer", "chat_answer"])
        #expect(Set(calls.dropFirst().map { $0.body }).count == 1)
        #expect(try await lines(of: chat, in: usage) == ["Food?", "search", explained])
    }
    
    @Test func aRepeatOfTheAnswerAfterARelaunchKeepsItsValues() async throws {
        let (usage, manager, server) = try made([.search, .refused(.aiFailed, 502), .refused(.aiFailed, 502), .words("Since {d411}")])
        let chat = try seen(manager, in: usage)
        let question = try await ask("Food?", in: chat, manager, usage)
        
        let relaunched = assistant(in: usage)
        relaunched.visibleChatID = chat
        await retry(question, relaunched, usage)
        
        let calls = server.calls
        #expect(calls.map { $0.task } == ["chat", "chat_answer", "chat_answer", "chat_answer"])
        #expect(Set(calls.dropFirst().map { $0.body }).count == 1)
        guard case .answer(let answer)? = try await usage.chats.loadMessages(of: chat).last?.payload else {
            Issue.record("The words are an answer")
            return
        }
        #expect(answer.text == "Since {d411}")
        #expect(answer.values.keys.sorted() == ["d411"])
    }
    
    @Test func anAnswerWhoseCallIsOverGetsANewCallOfTheSamePlan() async throws {
        let (usage, manager, server) = try made([.search, .refused(.alreadyDone), .words(explained)])
        let chat = try seen(manager, in: usage)
        
        let question = try await ask("Food?", in: chat, manager, usage)
        await retry(question, manager, usage)
        
        let calls = server.calls
        try #require(calls.count == 3)
        #expect(calls[1].id != calls[2].id)
        #expect(calls[1].parentID == calls[0].id)
        #expect(calls[2].parentID == calls[0].id)
        #expect(calls[1].text == calls[2].text)
        #expect(try await lines(of: chat, in: usage) == ["Food?", "search", explained])
    }
    
    @Test(arguments: [AIFailureCode.limit, .budget])
    func aLimitEndsTheQuestionWithoutARepeat(_ code: AIFailureCode) async throws {
        let (usage, manager, server) = try made([.refused(code, 429), .greeting])
        let chat = try seen(manager, in: usage)
        
        let question = try await ask("Hello", in: chat, manager, usage)
        
        #expect(server.calls.count == 1)
        #expect(usage.chats.turn(id: question)?.phase == .planFailed)
        #expect(usage.chats.turn(id: question)?.state.failure == code)
        #expect(try await lines(of: chat, in: usage) == ["Hello"])
    }
    
    // MARK: - Stop
    
    @Test func stoppingBeforeTheRequestIsSentCostsNothing() async throws {
        let (usage, manager, server) = try made([.greeting])
        let chat = try seen(manager, in: usage)
        _ = await usage.run { await manager.send("Hello", to: chat) }
        let question = try #require(manager.turn?.questionID)
        
        usage.run { manager.stop() }
        
        #expect(usage.chats.turn(id: question)?.phase == .stopped)
        #expect(server.calls.isEmpty)
        
        await retry(question, manager, usage)
        
        #expect(server.calls.count == 1)
        #expect(try await lines(of: chat, in: usage) == ["Hello", hello])
    }
    
    @Test func aStoppedPlanIsRepeatedWithTheSameCall() async throws {
        let gate = Gate()
        let (usage, manager, server) = try made([.held(gate, .greeting), .greeting])
        let chat = try seen(manager, in: usage)
        _ = await usage.run { await manager.send("Hello", to: chat) }
        let question = try #require(manager.turn?.questionID)
        await gate.waitUntilReached()
        
        usage.run { manager.stop() }
        gate.open()
        
        #expect(manager.turn?.isLive == false)
        #expect(usage.chats.turn(id: question)?.phase == .stopped)
        
        await retry(question, manager, usage)
        
        #expect(server.calls.count == 2)
        #expect(Set(server.calls.map { $0.body }).count == 1)
        #expect(try await lines(of: chat, in: usage) == ["Hello", hello])
    }
    
    @Test func aStoppedAnswerKeepsItsCardAndIsRepeatedAlone() async throws {
        let gate = Gate()
        let (usage, manager, server) = try made([.search, .held(gate, .words("Late")), .words(explained)])
        let chat = try seen(manager, in: usage)
        _ = await usage.run { await manager.send("Food?", to: chat) }
        let question = try #require(manager.turn?.questionID)
        await gate.waitUntilReached()
        
        usage.run { manager.stop() }
        gate.open()
        
        #expect(try await lines(of: chat, in: usage) == ["Food?", "search"])
        
        await retry(question, manager, usage)
        
        let calls = server.calls
        #expect(calls.map { $0.task } == ["chat", "chat_answer", "chat_answer"])
        #expect(Set(calls.dropFirst().map { $0.body }).count == 1)
        #expect(try await lines(of: chat, in: usage) == ["Food?", "search", explained])
    }
    
    @Test func aStoppedAnswerKeepsTheWordsOfThePlanOnce() async throws {
        let gate = Gate()
        let (usage, manager, _) = try made([.plan(#"{"op":"search","intent":"explain"}"#, text: offer), .held(gate, .words("Late")), .words(explained)])
        let chat = try seen(manager, in: usage)
        _ = await usage.run { await manager.send("Food?", to: chat) }
        let question = try #require(manager.turn?.questionID)
        await gate.waitUntilReached()
        
        usage.run { manager.stop() }
        gate.open()
        
        #expect(try await lines(of: chat, in: usage) == ["Food?", "search", offer])
        
        await retry(question, manager, usage)
        
        #expect(try await lines(of: chat, in: usage) == ["Food?", "search", offer, explained])
    }
    
    // MARK: - Failed writes
    
    @Test func cardsBuiltBeforeTheDataWasErasedMakeNoChat() async throws {
        let (usage, manager, _) = try made([])
        let op = AssistantOp(kind: .show, type: "debts")
        
        let asked = Task { await usage.run { await manager.runLocal(op, label: "Debts", to: nil) } }
        await Task.yield()
        usage.stack.erase()
        
        #expect(await asked.value == nil)
        #expect(!usage.chats.hasChats())
        #expect(await usage.run { await manager.runLocal(op, label: "Debts", to: nil) } != nil)
    }
    
    @Test func aQuestionThatCannotBeSavedLeavesNoEmptyChat() async throws {
        let (usage, manager, server) = try made([.greeting])
        let long = String(repeating: "a", count: AssistantStore.payloadLimit)
        let op = AssistantOp(kind: .show, type: "debts")
        
        #expect(await usage.run { await manager.send(long, to: nil) } == nil)
        #expect(await usage.run { await manager.runLocal(op, label: long, to: nil) } == nil)
        #expect(!usage.chats.hasChats())
        
        let chat = try seen(manager, in: usage)
        
        #expect(await usage.run { await manager.send(long, to: chat) } == nil)
        #expect(usage.chats.chatExists(chat))
        #expect(server.calls.isEmpty)
    }
    
    @Test func theWordsStayWhenTheirCardCannotBeReplaced() async throws {
        let (usage, _, _) = try made([])
        let chat = try seededChat(in: usage.chats).id
        let card = try usage.chats.append(.show(ShowCard(type: .debts, day: "2026-11-28")), id: UUID(), to: chat, now: Usage.now)
        let words = AssistantAnswer(text: explained, points: [], values: [:], describes: [card.id])
        _ = try usage.chats.append(.answer(words), id: UUID(), to: chat, now: Usage.now)
        let op = AssistantOp(kind: .show, type: "goals")
        let failing = usage.run {
            AssistantManager(source: AssistantSnapshotSource {
                try? usage.chats.delete(messageIDs: [card.id])
                return .light
            })
        }
        
        await usage.run { await failing.rerun(cardID: card.id, in: chat, with: op) }
        
        #expect(try await lines(of: chat, in: usage) == [explained])
    }
    
    @Test func theWordsGoWithTheNumbersTheyDescribed() async throws {
        let (usage, manager, _) = try made([])
        let chat = try seededChat(in: usage.chats).id
        let card = try usage.chats.append(.show(ShowCard(type: .debts, day: "2026-11-28")), id: UUID(), to: chat, now: Usage.now)
        let words = AssistantAnswer(text: explained, points: [], values: [:], describes: [card.id])
        _ = try usage.chats.append(.answer(words), id: UUID(), to: chat, now: Usage.now)
        
        await usage.run { await manager.rerun(cardID: card.id, in: chat, with: AssistantOp(kind: .show, type: "goals")) }
        
        #expect(try await lines(of: chat, in: usage) == ["show"])
    }
    
    // MARK: - An answer nobody waits for
    
    @Test func aChatDeletedDuringTheAnswerStaysDeleted() async throws {
        let gate = Gate()
        let (usage, manager, server) = try made([.held(gate, .search), .greeting])
        let chat = try seen(manager, in: usage)
        let other = try seededChat(in: usage.chats).id
        manager.texts[chat] = "Draft"
        _ = await usage.run { await manager.send("Food?", to: chat) }
        await gate.waitUntilReached()
        
        try await usage.run { try await manager.deleteChat(chat) }
        
        #expect(manager.turn == nil)
        #expect(manager.texts[chat] == nil)
        
        gate.open()
        manager.visibleChatID = other
        try await ask("Hello", in: other, manager, usage)
        
        #expect(server.calls.map { $0.task } == ["chat", "chat"])
        #expect(try await usage.chats.loadChats().map { $0.id } == [other])
        #expect(try await lines(of: chat, in: usage).isEmpty)
        #expect(try usage.stack.count(of: AssistantTurnEntity.self) == 0)
    }
    
    @Test func signingOutDuringTheAnswerLeavesNoWords() async throws {
        let gate = Gate()
        let (usage, manager, server) = try made([.search, .held(gate, .words("Late")), .greeting])
        let chat = try seen(manager, in: usage)
        let other = try seededChat(in: usage.chats).id
        _ = await usage.run { await manager.send("Food?", to: chat) }
        await gate.waitUntilReached()
        
        manager.cancelAll()
        
        #expect(manager.turn == nil)
        
        gate.open()
        try await ask("Hello", in: other, manager, usage)
        
        #expect(server.calls.count == 3)
        #expect(try await lines(of: chat, in: usage) == ["Food?", "search"])
    }
    
    @Test func onlyOneOfTwoQuestionsIsAsked() async throws {
        let gate = Gate()
        let (usage, manager, server) = try made([.held(gate, .greeting)])
        let other = try seededChat(in: usage.chats).id
        
        let asked = await usage.run {
            async let first = manager.send("First", to: nil)
            async let second = manager.send("Second", to: nil)
            return await [first, second].compactMap(\.self)
        }
        await gate.waitUntilReached()
        
        #expect(asked.count == 1)
        #expect(await usage.run { await manager.send("Third", to: other) } == nil)
        #expect(try usage.stack.count(of: AssistantMessageEntity.self) == 1)
        
        gate.open()
        await until { manager.turn?.isLive == false }
        
        #expect(server.calls.count == 1)
        #expect(try await usage.chats.loadChats().count == 2)
    }
    
    // MARK: - Helpers
    
    private func made(_ replies: [AIServer.Reply]) throws -> (usage: Usage, manager: AssistantManager, server: AIServer) {
        let server = AIServer(replies)
        let usage = try Usage.withAI(server)
        _ = try usage.spend(1_000, on: "2026-11-20", note: "Nikora")
        return (usage, assistant(in: usage), server)
    }
    
    private func assistant(in usage: Usage) -> AssistantManager {
        usage.run { AssistantManager(source: AssistantSnapshotSource { .light }) }
    }
    
    private func seen(_ manager: AssistantManager, in usage: Usage) throws -> UUID {
        let chat = try seededChat(in: usage.chats).id
        manager.visibleChatID = chat
        return chat
    }
    
    @discardableResult
    private func ask(_ text: String, in chat: UUID, _ manager: AssistantManager, _ usage: Usage) async throws -> UUID {
        let asked = await usage.run { await manager.send(text, to: chat) }
        try #require(asked == chat)
        await until { manager.turn?.isLive == false }
        return try #require(manager.turn?.questionID)
    }
    
    private func retry(_ question: UUID, _ manager: AssistantManager, _ usage: Usage) async {
        usage.run { manager.retry(questionID: question) }
        await until { manager.turn?.isLive == false }
    }
    
    private func leftOut(of chat: UUID, in usage: Usage) async throws -> [Int] {
        try await usage.chats.loadMessages(of: chat).compactMap { message in
            guard case .reply(let reply) = message.payload else { return nil }
            return reply.leftOut
        }
    }
    
    private func lines(of chat: UUID, in usage: Usage) async throws -> [String] {
        try await usage.chats.loadMessages(of: chat).map { message in
            switch message.payload {
            case .question(let question): question.text
            case .reply(let reply): reply.code.rawValue
            case .search: "search"
            case .show: "show"
            case .drafts: "drafts"
            case .answer(let answer): answer.text
            default: "other"
            }
        }
    }
}
