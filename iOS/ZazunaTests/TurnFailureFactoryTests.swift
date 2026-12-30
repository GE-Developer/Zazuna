//
//  TurnFailureFactoryTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct TurnFailureFactoryTests {
    private let chatID = UUID()
    private let morning = Fixture.moment("2026-11-28", 9)
    private let status = AIStatusText(locale: Locale(identifier: "en_US"), task: .chat)
    private let retry = CommonTitles().retry
    
    // MARK: - Place
    
    @Test func theNoteStandsUnderTheLastShownMessageOfItsQuestion() {
        let first = question()
        let card = card()
        let second = question()
        let hidden = message(.answer(AssistantAnswer(text: " \n", points: [], values: [:], describes: [card.id])))
        let messages = [first, message(.reply(AssistantReplyLine(code: .unclear))), card, hidden, second, message(.notice)]
        
        let items = items(for: [turn(first, .stopped), turn(second, .planFailed)], in: messages)
        
        #expect(items.mapValues(\.questionID) == [card.id: first.id, second.id: second.id])
    }
    
    @Test func aFinishedTurnAndATurnOfAnotherQuestionHaveNoNote() {
        let question = question()
        let gone = self.question()
        
        #expect(items(for: [turn(question, .done), turn(gone, .planFailed)], in: [question]).isEmpty)
    }
    
    // MARK: - Questions without a card
    
    @Test func onlyTheLatestQuestionCanBeRepeated() {
        for phase in [AssistantTurnPhase.planFailed, .planning, .searching, .stopped] {
            let older = question()
            let latest = question()
            let items = items(for: [turn(older, phase), turn(latest, phase)], in: [older, latest])
            
            #expect(items[older.id] == TurnFailureItem(questionID: older.id, title: L10n("Assistant.notAnswered"), reason: nil, actionTitle: nil, opensPaywall: false, isQuiet: true), "\(phase)")
            #expect(items[latest.id]?.isQuiet == (phase == .stopped), "\(phase)")
            #expect(items[latest.id]?.actionTitle == retry, "\(phase)")
            #expect(items[latest.id]?.title == (phase == .stopped ? L10n("Assistant.stopped") : L10n("Assistant.failed")), "\(phase)")
        }
    }
    
    @Test func aQuestionLeftBehindIsNotRepeatedEvenWhenItIsTheLatest() {
        let item = note(.notAnswered)
        
        #expect(item?.title == L10n("Assistant.notAnswered"))
        #expect(item?.actionTitle == nil)
    }
    
    @Test func aMissingPlanOpensThePaywallOnlyWithoutPremium() {
        let free = note(.planFailed, code: .noPlan, isPremium: false)
        let gifted = note(.planFailed, code: .noPlan, isPremium: true, canPurchase: false)
        let line = status.failure(AIFailure(.noPlan), canPurchase: false)
        
        #expect(free?.opensPaywall == true)
        #expect(free?.actionTitle == L10n("Assistant.getPremium"))
        #expect([free?.title, free?.reason] == [L10n("Assistant.failed"), L10n("Trends.closed")])
        #expect(gifted?.opensPaywall == false)
        #expect(gifted?.actionTitle == retry)
        #expect([gifted?.title, gifted?.reason] == [line.title, line.message])
    }
    
    @Test func aSpentLimitIsNotExplainedTwice() {
        for code in [AIFailureCode.limit, .attempts, .budget] {
            let item = note(.planFailed, code: code)
            
            #expect(item?.reason == nil, "\(code)")
            #expect(item?.actionTitle == retry, "\(code)")
        }
    }
    
    @Test func tryAgainWaitsUntilTheComposerCanSend() {
        for code in [nil, AIFailureCode.limit, .attempts, .budget] {
            #expect(note(.planFailed, code: code, canPost: false)?.actionTitle == nil, "\(String(describing: code))")
        }
        
        #expect(note(.planFailed, code: .offline, canPost: false)?.actionTitle == retry)
        #expect(note(.planFailed, code: .noPlan, isPremium: false, canPost: false)?.opensPaywall == true)
    }
    
    @Test func nothingIsRepeatedWhileAnAnswerIsWritten() {
        #expect(note(.stopped, isBusy: true)?.actionTitle == nil)
        #expect(note(.planFailed, isBusy: true)?.actionTitle == nil)
        #expect(note(.planFailed, code: .offline, isBusy: true)?.actionTitle == nil)
        #expect(stepNote(.stepFailed, isBusy: true)?.actionTitle == nil)
        #expect(stepNote(.stopped, isBusy: true)?.title == L10n("Assistant.stopped"))
        #expect(note(.planFailed, code: .noPlan, isPremium: false, isBusy: true)?.actionTitle == L10n("Assistant.getPremium"))
    }
    
    @Test func theReasonDecidesWhetherToTryAgain() {
        let offline = note(.planFailed, code: .offline)
        let unreadable = note(.planFailed, code: .unreadable)
        
        #expect(offline?.reason == status.failure(AIFailure(.offline), canPurchase: true).message)
        #expect(offline?.actionTitle == retry)
        #expect(unreadable?.reason == status.failure(AIFailure(.unreadable), canPurchase: true).message)
        #expect(unreadable?.actionTitle == nil)
        #expect([offline, unreadable].allSatisfy { $0?.title == L10n("Assistant.failed") && $0?.isQuiet == false })
    }
    
    // MARK: - Cards without words
    
    @Test func aCardWithoutWordsHasAQuietNoteWithRetry() {
        let expected = [
            (AssistantTurnPhase.stopped, L10n("Assistant.stopped")), (.notAnswered, L10n("Assistant.stopped")),
            (.stepFailed, L10n("Chat.noExplanation")), (.stepping, L10n("Chat.noExplanation"))
        ]
        
        for (phase, title) in expected {
            let item = stepNote(phase, code: .server)
            
            #expect(item?.title == title, "\(phase)")
            #expect(item?.reason == nil, "\(phase)")
            #expect(item?.isQuiet == true, "\(phase)")
            #expect(item?.actionTitle == retry, "\(phase)")
        }
    }
    
    @Test func wordsAreNotRepeatedForAChangedCardAnOlderQuestionOrALostParent() {
        #expect(stepNote(.stopped, edition: 1)?.actionTitle == nil)
        #expect(stepNote(.stepFailed, edition: 1)?.actionTitle == nil)
        #expect(stepNote(.stepFailed, code: .noParent)?.actionTitle == nil)
        #expect(stepNote(.stepFailed, code: .parentLimit)?.actionTitle == nil)
        #expect(stepNote(.stepFailed, isLatest: false)?.actionTitle == nil)
        #expect(stepNote(.stepFailed, isLatest: false)?.title == L10n("Chat.noExplanation"))
        #expect(stepNote(.stepFailed)?.actionTitle == retry)
    }
    
    // MARK: - Helpers
    
    private func message(_ payload: AssistantPayload) -> AssistantMessage {
        AssistantMessage(id: UUID(), chatID: chatID, order: 0, createdAt: morning, payload: payload)
    }
    
    private func question() -> AssistantMessage {
        message(.question(AssistantQuestion(text: "Сколько на кафе?")))
    }
    
    private func card(edition: Int = 0) -> AssistantMessage {
        message(.search(SearchCard(edition: edition, query: SearchQuery(), day: "2026-11-28", baseCode: Usage.baseCode)))
    }
    
    private func turn(_ question: AssistantMessage, _ phase: AssistantTurnPhase, code: AIFailureCode? = nil) -> AssistantTurnRecord {
        var state = AssistantTurnState(planCallID: "plan", planBody: Data(), startedAt: morning, maps: ContextMaps())
        state.failure = code
        return AssistantTurnRecord(id: question.id, chatID: chatID, phase: phase, state: state, isUnseen: false, createdAt: morning)
    }
    
    private func items(
        for turns: [AssistantTurnRecord],
        in messages: [AssistantMessage],
        isPremium: Bool = true,
        canPurchase: Bool = true,
        canPost: Bool = true,
        isBusy: Bool = false
    ) -> [UUID: TurnFailureItem] {
        TurnFailureFactory(isPremium: isPremium, canPurchase: canPurchase, canPost: canPost, isBusy: isBusy, status: status).items(for: turns, in: messages)
    }
    
    private func note(
        _ phase: AssistantTurnPhase,
        code: AIFailureCode? = nil,
        isPremium: Bool = true,
        canPurchase: Bool = true,
        canPost: Bool = true,
        isBusy: Bool = false
    ) -> TurnFailureItem? {
        let question = question()
        let turns = [turn(question, phase, code: code)]
        return items(for: turns, in: [question], isPremium: isPremium, canPurchase: canPurchase, canPost: canPost, isBusy: isBusy)[question.id]
    }
    
    private func stepNote(
        _ phase: AssistantTurnPhase,
        code: AIFailureCode? = nil,
        edition: Int = 0,
        isLatest: Bool = true,
        isBusy: Bool = false
    ) -> TurnFailureItem? {
        let question = question()
        let card = card(edition: edition)
        var turn = turn(question, phase, code: code)
        turn.state.stepBody = Data()
        turn.state.describes = [DescribedCard(id: card.id, edition: 0)]
        return items(for: [turn], in: [question, card] + (isLatest ? [] : [self.question()]), isBusy: isBusy)[card.id]
    }
}
