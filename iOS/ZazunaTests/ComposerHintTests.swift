//
//  ComposerHintTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct ComposerHintTests {
    private let now = Fixture.moment("2026-12-15", 15)
    private let status = AIStatusText(locale: Locale(identifier: "en_US"), task: .chat)
    
    @Test func plentyLeftSendsWithoutAHint() {
        let ready = hint(availability: .ready(AIUsage(used: 2, limit: 10)))
        
        #expect(ready.text == nil)
        #expect(ready.canSend)
        #expect(!ready.isFull && !ready.showsUltra && !ready.showsPremium && !ready.showsUpdate)
    }
    
    @Test func anEmptyFieldCanNotSend() {
        let empty = hint(" \n ")
        
        #expect(empty.text == nil)
        #expect(!empty.canSend)
    }
    
    @Test func aFifthLeftShowsTheCount() {
        let few = hint(availability: .ready(AIUsage(used: 8, limit: 10)))
        
        #expect(few.text == String(format: L10n("AI.left"), 2, 10))
        #expect(few.canSend)
    }
    
    @Test func exhaustedWaitsAndOffersUltraToPremium() {
        let usage = AIUsage(used: 10, limit: 10, resetsAt: now.addingTimeInterval(3_600))
        let premium = hint(availability: .exhausted(usage, plan: "premium"))
        
        #expect(premium.text == String(format: L10n("AI.more"), status.resetText(usage.resetsAt, now: now)))
        #expect(!premium.canSend)
        #expect(premium.showsUltra)
        #expect(!hint(availability: .exhausted(usage, plan: "ultra")).showsUltra)
        #expect(!hint(availability: .exhausted(usage, plan: "premium"), canPurchase: false).showsUltra)
    }
    
    @Test func restingNamesWhenItEndsAndWhatElseRests() {
        let date = Fixture.day("2027-01-01")
        let resting = hint(availability: .resting(date))
        
        #expect(resting.text == String(format: L10n("Assistant.resting"), status.resetText(date, now: now)))
        #expect(!resting.canSend)
    }
    
    @Test func unavailableOrHiddenCanNotSend() {
        for availability in [AIAvailability.unavailable, .hidden] {
            let blocked = hint(availability: availability)
            
            #expect(blocked.text == L10n("AI.unavailable"))
            #expect(!blocked.canSend)
        }
    }
    
    @Test func anOldAppOffersTheUpdate() {
        let update = hint(availability: .updateRequired)
        
        #expect(update.text == L10n("AI.update.message"))
        #expect(update.showsUpdate)
        #expect(!update.canSend)
    }
    
    @Test func premiumEndedOffersPremium() {
        let ended = hint(availability: .paywall)
        
        #expect(ended.text == L10n("Trends.closed"))
        #expect(ended.showsPremium)
        #expect(!ended.canSend)
    }
    
    @Test func offlineCanNotSend() {
        let offline = hint(isOnline: false)
        
        #expect(offline.text == L10n("Paywall.error.network"))
        #expect(!offline.canSend)
    }
    
    @Test func theCapCountsUTF16CodeUnits() {
        let emoji = hint(String(repeating: "😀", count: 300))
        
        #expect(hint(String(repeating: "a", count: ComposerHint.maxLength)).canSend)
        #expect(hint(String(repeating: "😀", count: ComposerHint.maxLength / 2)).canSend)
        #expect(!hint(String(repeating: "a", count: ComposerHint.maxLength + 1)).canSend)
        #expect(emoji.text == L10n("Chat.tooLong"))
        #expect(!emoji.canSend)
    }
    
    @Test func anotherChatAnsweringBlocksThisOne() {
        let elsewhere = hint(isAnsweringElsewhere: true)
        
        #expect(elsewhere.text == L10n("Assistant.otherChat"))
        #expect(!elsewhere.canSend)
    }
    
    @Test func thisChatAnsweringOnlyStops() {
        let answering = hint(isAnswering: true)
        
        #expect(answering.text == nil)
        #expect(!answering.canSend)
    }
    
    @Test func aChatIsFullOnceNoTurnFits() {
        let limit = AssistantStore.messageLimit - AssistantStore.turnRoom
        let full = hint(messageCount: limit + 1)
        
        #expect(!hint(messageCount: limit).isFull)
        #expect(full.isFull)
        #expect(full.text == L10n("Assistant.full"))
        #expect(!full.canSend)
    }
    
    private func hint(
        _ draft: String = "Coffee 4.50",
        availability: AIAvailability = .ready(nil),
        isOnline: Bool = true,
        isAnswering: Bool = false,
        isAnsweringElsewhere: Bool = false,
        messageCount: Int = 0,
        canPurchase: Bool = true
    ) -> ComposerHint {
        ComposerHint(
            draft: draft,
            availability: availability,
            isOnline: isOnline,
            isAnswering: isAnswering,
            isAnsweringElsewhere: isAnsweringElsewhere,
            messageCount: messageCount,
            canPurchase: canPurchase,
            status: status,
            now: now
        )
    }
}
