//
//  BalanceSettingsTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct BalanceSettingsTests {
    private let key = AppStorageKey.balance.key
    
    private func currency() -> CurrencyManager {
        let defaults = TestPlace.defaults()
        defaults.set("RUB", forKey: AppStorageKey.baseCurrency.key)
        return CurrencyManager(defaults: defaults, cacheURL: TestPlace.root.appending(path: UUID().uuidString))
    }
    
    @Test func newAccountIsUnanswered() {
        let settings = BalanceSettings(defaults: TestPlace.defaults())
        
        #expect(settings.choice == .unanswered)
        #expect(!settings.choice.isAnswered)
        #expect(!settings.isOn)
        #expect(!settings.isAsking)
    }
    
    @Test func choosingOnStoresTrueAndCallsTheHook() {
        let defaults = TestPlace.defaults()
        let settings = BalanceSettings(defaults: defaults)
        var calls = 0
        settings.onChange = { calls += 1 }
        
        settings.choose(true)
        
        #expect(settings.choice == .on)
        #expect(settings.isOn)
        #expect(calls == 1)
        #expect(defaults.object(forKey: key) as? Bool == true)
        #expect(BalanceSettings(defaults: defaults).choice == .on)
        
        settings.ask(isNewAccount: true, hasServerSettings: true, hasRecords: false)
        
        #expect(!settings.isAsking)
    }
    
    @Test func skippingStoresFalse() {
        let defaults = TestPlace.defaults()
        let settings = BalanceSettings(defaults: defaults)
        settings.ask(isNewAccount: true, hasServerSettings: true, hasRecords: false)
        
        #expect(settings.isAsking)
        
        settings.choose(false)
        
        #expect(settings.choice == .off)
        #expect(settings.choice.isAnswered)
        #expect(!settings.isOn)
        #expect(!settings.isAsking)
        #expect(defaults.object(forKey: key) as? Bool == false)
        #expect(BalanceSettings(defaults: defaults).choice == .off)
    }
    
    @Test func unansweredSendsNoField() {
        let settings = BalanceSettings(defaults: TestPlace.defaults())
        
        #expect(settings.syncFields.isEmpty)
    }
    
    @Test func answeredSendsABool() {
        let settings = BalanceSettings(defaults: TestPlace.defaults())
        
        settings.choose(false)
        
        #expect(settings.syncFields == [SyncSettingsField.balance: .bool(false)])
        
        settings.choose(true)
        
        #expect(settings.syncFields == [SyncSettingsField.balance: .bool(true)])
        #expect(SyncSettingsField.balance == SyncSettingsField.dataPrefix + "isBalanceOn")
    }
    
    @Test func serverAnswerIsAppliedWithoutTheHook() {
        let defaults = TestPlace.defaults()
        let settings = BalanceSettings(defaults: defaults)
        var calls = 0
        settings.onChange = { calls += 1 }
        
        settings.applySync([SyncSettingsField.baseCurrency: .string("GEL"), SyncSettingsField.name: .null])
        
        #expect(settings.choice == .unanswered)
        #expect(defaults.object(forKey: key) == nil)
        
        settings.applySync([SyncSettingsField.balance: .bool(true)])
        
        #expect(settings.choice == .on)
        #expect(defaults.object(forKey: key) as? Bool == true)
        #expect(calls == 0)
    }
    
    @Test func askingNeedsANewAccountServerSettingsNoRecordsAndNoAnswer() {
        let flags = [false, true]
        var asked = 0
        
        for isAnswered in flags {
            for isNewAccount in flags {
                for hasServerSettings in flags {
                    for hasRecords in flags {
                        let settings = BalanceSettings(defaults: TestPlace.defaults())
                        if isAnswered {
                            settings.choose(false)
                        }
                        
                        settings.ask(isNewAccount: isNewAccount, hasServerSettings: hasServerSettings, hasRecords: hasRecords)
                        
                        let expected = !isAnswered && isNewAccount && hasServerSettings && !hasRecords
                        #expect(settings.isAsking == expected, "answered \(isAnswered), new \(isNewAccount), settings \(hasServerSettings), records \(hasRecords)")
                        asked += settings.isAsking ? 1 : 0
                    }
                }
            }
        }
        
        #expect(asked == 1)
    }
    
    @Test func answerFromAnotherDeviceStopsAsking() {
        let settings = BalanceSettings(defaults: TestPlace.defaults())
        settings.ask(isNewAccount: true, hasServerSettings: true, hasRecords: false)
        
        #expect(settings.isAsking)
        
        settings.applySync([SyncSettingsField.balance: .bool(false)])
        
        #expect(!settings.isAsking)
        #expect(settings.choice == .off)
        
        settings.ask(isNewAccount: true, hasServerSettings: true, hasRecords: false)
        
        #expect(!settings.isAsking)
    }
    
    @Test func resetRereadsTheStoredAnswerAndStopsAsking() {
        let defaults = TestPlace.defaults()
        let settings = BalanceSettings(defaults: defaults)
        settings.ask(isNewAccount: true, hasServerSettings: true, hasRecords: false)
        defaults.set(true, forKey: key)
        
        settings.reset()
        
        #expect(settings.choice == .on)
        #expect(!settings.isAsking)
        
        defaults.removeObject(forKey: key)
        settings.reset()
        
        #expect(settings.choice == .unanswered)
        #expect(!settings.isAsking)
    }
    
    @Test func choosingTheBaseRecordsItsField() {
        let currency = currency()
        var recorded: [Set<String>] = []
        currency.onChange = { recorded.append($0) }
        
        currency.choose(base: "GEL")
        
        #expect(currency.baseCode == "GEL")
        #expect(recorded == [[SyncSettingsField.baseCurrency]])
    }
    
    @Test func choosingTheEntryRecordsItsField() {
        let currency = currency()
        var recorded: [Set<String>] = []
        currency.onChange = { recorded.append($0) }
        
        currency.choose(entry: "USD")
        
        #expect(currency.entryChoice == "USD")
        #expect(currency.entryCode == "USD")
        
        currency.choose(entry: nil)
        
        #expect(currency.entryChoice == nil)
        #expect(recorded == [[SyncSettingsField.entryCurrency], [SyncSettingsField.entryCurrency]])
    }
    
    @Test func appliedCurrencyIsNotRecorded() {
        let currency = currency()
        var recorded: [Set<String>] = []
        currency.onChange = { recorded.append($0) }
        
        currency.applySync([SyncSettingsField.baseCurrency: .string("EUR"), SyncSettingsField.entryCurrency: .string("USD")])
        
        #expect(currency.baseCode == "EUR")
        #expect(currency.entryChoice == "USD")
        #expect(recorded.isEmpty)
    }
}
