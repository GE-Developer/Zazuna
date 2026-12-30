//
//  AIStatusTextTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct AIStatusTextTests {
    private let locale = Locale(identifier: "en_US")
    private let now = Fixture.moment("2026-12-15", 15)
    private let codes: [AIFailureCode] = [
        .badRequest, .updateRequired, .tooLarge, .unauthorized, .denied, .consentRequired, .noPlan, .conflict, .inProgress,
        .alreadyDone, .expired, .rate, .limit, .attempts, .budget, .pageCeiling, .noParent, .parentLimit, .aiOff,
        .busy, .unavailable, .aiBusy, .aiUnavailable, .aiTimeout, .aiFailed, .unreadable, .offline, .timedOut,
        .server, .cancelled, .unknown
    ]
    
    private var text: AIStatusText {
        AIStatusText(locale: locale, task: .chat)
    }
    
    @Test func everyFailureHasATitleAndAMessage() {
        for code in codes {
            let line = text.failure(AIFailure(code), canPurchase: true)
            
            #expect(!line.title.isEmpty, "\(code.rawValue)")
            #expect(!line.message.isEmpty, "\(code.rawValue)")
        }
    }
    
    @Test func aMissingParentEndsInTheQuietLineWithoutRetry() {
        for code in [AIFailureCode.noParent, .parentLimit] {
            let line = text.failure(AIFailure(code), canPurchase: true)
            
            #expect(line.message == L10n("Chat.noExplanation"))
            #expect(line.action == .none)
            #expect(!line.isRetryable)
        }
    }
    
    @Test func anOldAppIsAskedToUpdate() {
        let line = text.failure(AIFailure(.updateRequired), canPurchase: false)
        
        #expect(line.title == L10n("Sync.Update.title"))
        #expect(line.message == L10n("AI.update.message"))
        #expect(line.action == .update)
        #expect(!line.isRetryable)
        #expect(text.footer(.updateRequired, now: now) == L10n("AI.update.message"))
    }
    
    @Test func passingFailuresOfferAnotherTry() {
        for code in [AIFailureCode.server, .busy, .aiTimeout, .timedOut, .offline, .noPlan, .alreadyDone] {
            let line = text.failure(AIFailure(code), canPurchase: true)
            
            #expect(line.action == .retry, "\(code.rawValue)")
            #expect(line.isRetryable, "\(code.rawValue)")
        }
        for code in [AIFailureCode.badRequest, .tooLarge, .unreadable] {
            #expect(!text.failure(AIFailure(code), canPurchase: true).isRetryable, "\(code.rawValue)")
        }
    }
    
    @Test func aPremiumLimitOffersUltraOnlyWhenItCanBeBought() {
        let resetsAt = now.addingTimeInterval(3_600)
        let premium = AIFailure(.limit, resetsAt: resetsAt, plan: "premium")
        
        #expect(text.failure(premium, canPurchase: true).action == .ultra)
        #expect(text.failure(premium, canPurchase: false).action == .none)
        #expect(text.failure(AIFailure(.limit, resetsAt: resetsAt, plan: "ultra"), canPurchase: true).action == .none)
        #expect(text.failure(premium, canPurchase: true).feedback == .warning)
        #expect(text.failure(AIFailure(.attempts, resetsAt: resetsAt), canPurchase: true).feedback == .warning)
        #expect(text.failure(AIFailure(.budget), canPurchase: true).feedback == .warning)
    }
    
    @Test func theFooterShowsOnlyTheLastFifth() {
        let low = AIUsage(used: 8, limit: 10)
        
        #expect(text.footer(.ready(AIUsage(used: 7, limit: 10)), now: now) == nil)
        #expect(text.footer(.ready(low), now: now) == String(format: L10n("AI.left"), 2, 10))
        #expect(text.footer(.ready(nil), now: now) == nil)
        #expect(text.footer(.hidden, now: now) == nil)
        #expect(text.footer(.paywall, now: now) == nil)
        #expect(text.footer(.unavailable, now: now) == L10n("AI.unavailable"))
        #expect(text.footer(.exhausted(AIUsage(used: 10, limit: 10), plan: nil), now: now) == String(format: L10n("AI.more"), text.resetText(nil, now: now)))
    }
    
    @Test func theResetIsATimeWithinADayAndADateBeyond() {
        let soon = now.addingTimeInterval(3 * 3_600)
        let later = now.addingTimeInterval(3 * 24 * 3_600)
        
        #expect(text.resetText(soon, now: now) == soon.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(locale)))
        #expect(text.resetText(later, now: now) == later.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(locale)))
        #expect(text.resetText(nil, now: now).isEmpty)
    }
}
