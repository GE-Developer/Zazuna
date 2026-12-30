//
//  AIAccessTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct AIAccessTests {
    private let chat = AITask.chat.rawValue
    private let answer = AITask.chatAnswer.rawValue
    private let receipt = AITask.receipt.rawValue
    private let probe = AITask.importProbe.rawValue
    
    @Test func anOldAppKeepsTheEntriesForPayersAndGiftsAndAsksForAnUpdate() {
        for isGiftActive in [false, true] {
            let old = access(isGiftActive: isGiftActive, isUpdateRequired: true)
            
            #expect(old.availability(for: chat) == .updateRequired)
            #expect(old.availability(for: receipt) == .updateRequired)
            #expect(old.availability(for: probe) == .updateRequired)
            #expect(old.isShown(chat, remembered: false))
        }
        #expect(access(isGiftActive: true, isUpdateRequired: true, quota: quota()).availability(for: chat) == .updateRequired)
    }
    
    @Test func thePlanComesBeforeTheUpdate() {
        #expect(access(isPremium: false, isUpdateRequired: true).availability(for: chat) == .paywall)
        #expect(access(isPremium: false, isUpdateRequired: true).isShown(chat, remembered: false))
    }
    
    @Test func aGiftWithoutAQuotaShowsWhatItShowedLastTime() {
        let gift = access(isGiftActive: true)
        
        #expect(gift.availability(for: chat) == .hidden)
        #expect(gift.isShown(chat, remembered: true))
        #expect(!gift.isShown(chat, remembered: false))
        #expect(access().availability(for: chat) == .ready(nil))
        #expect(access().isShown(chat, remembered: false))
    }
    
    @Test func theQuotaDecidesOnceItArrives() {
        let closed = quota(chat: AIUsage(used: 0, limit: 0))
        let spent = AIUsage(used: 10, limit: 10)
        let resting = quota(money: AIMoney(isAvailable: false, resetsAt: nil))
        
        #expect(access(quota: quota()).availability(for: chat) == .ready(AIUsage(used: 1, limit: 10)))
        #expect(access(isGiftActive: true, quota: closed).availability(for: chat) == .hidden)
        #expect(!access(isGiftActive: true, quota: closed).isShown(chat, remembered: true))
        #expect(access(quota: quota(chat: spent)).availability(for: chat) == .exhausted(spent, plan: "premium"))
        #expect(access(quota: resting).availability(for: chat) == .resting(nil))
        #expect(access(quota: resting).availability(for: answer) == .resting(nil))
        #expect(access(quota: quota()).availability(for: answer) == .ready(nil))
    }
    
    @Test func thePermissionIsAskedForOnlyWhenTheAICouldAnswer() {
        let spent = AIUsage(used: 10, limit: 10)
        
        #expect(access(quota: quota(hasConsent: false)).availability(for: chat) == .needsConsent)
        #expect(access(quota: quota(hasConsent: false)).availability(for: answer) == .needsConsent)
        #expect(access(quota: quota(hasConsent: false)).availability(for: receipt) == .needsConsent)
        #expect(access(quota: quota(hasConsent: false)).availability(for: probe) == .needsConsent)
        #expect(access(quota: quota(hasConsent: false, chat: spent)).availability(for: chat) == .exhausted(spent, plan: "premium"))
        #expect(access(isPremium: false, quota: quota(hasConsent: false)).availability(for: chat) == .paywall)
        #expect(access(isGiftActive: true, quota: quota(hasConsent: false)).isShown(chat, remembered: false))
    }
    
    private func access(
        isPremium: Bool = true,
        isGiftActive: Bool = false,
        isUpdateRequired: Bool = false,
        quota: AIQuota? = nil
    ) -> AIAccess {
        AIAccess(isPremium: isPremium, isGiftActive: isGiftActive, isUpdateRequired: isUpdateRequired, quota: quota)
    }
    
    private func quota(hasConsent: Bool = true, chat: AIUsage = AIUsage(used: 1, limit: 10), money: AIMoney? = nil) -> AIQuota {
        AIQuota(
            plan: "premium",
            isEnabled: true,
            hasConsent: hasConsent,
            tasks: [receipt, probe, AITask.importPart.rawValue, self.chat, answer],
            quick: AIUsage(used: 0, limit: 5),
            chat: chat,
            money: money
        )
    }
}
