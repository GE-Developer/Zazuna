//
//  AppStorageKeyTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Testing

struct AppStorageKeyTests {
    @Test func customKeysKeepTheirStoredStrings() {
        #expect(AppStorageKey.haptics.key == "isHapticsOn")
        #expect(AppStorageKey.language.key == "AppleLanguages")
        #expect(AppStorageKey.backgroundAnimation.key == "isBackgroundAnimated")
        #expect(AppStorageKey.balance.key == "isBalanceOn")
    }
    
    @Test(arguments: [
        (AppStorageKey.theme, "theme"),
        (.accentColor, "accentColor"),
        (.backgroundIntensity, "backgroundIntensity"),
        (.baseCurrency, "baseCurrency"),
        (.entryCurrency, "entryCurrency"),
        (.paymentSort, "paymentSort"),
        (.isGroupedByCategory, "isGroupedByCategory"),
        (.costMode, "costMode"),
        (.costPeriod, "costPeriod"),
        (.paymentsSegment, "paymentsSegment"),
        (.incomeSegment, "incomeSegment"),
        (.assetsSegment, "assetsSegment"),
        (.incomePeriod, "incomePeriod"),
        (.trendsFirstMonth, "trendsFirstMonth"),
        (.trendsLastMonth, "trendsLastMonth"),
        (.exportExcluded, "exportExcluded"),
        (.assistantShown, "assistantShown"),
        (.aiConsent, "aiConsent"),
        (.testTier, "testTier"),
        (.installID, "installID"),
        (.pendingPasswordAccount, "pendingPasswordAccount"),
        (.pendingAppleNames, "pendingAppleNames"),
        (.pendingSignUpName, "pendingSignUpName"),
        (.serverLinks, "serverLinks"),
        (.cachedGrant, "cachedGrant"),
        (.profileName, "profileName"),
        (.termsAcceptedAt, "termsAcceptedAt"),
        (.wipeRequested, "wipeRequested"),
        (.ownerUserID, "ownerUserID"),
        (.keptDataSince, "keptDataSince")
    ])
    func otherKeysAreStoredUnderTheirCaseNames(key: AppStorageKey, stored: String) {
        #expect(key.key == stored)
    }
    
    @Test func everyKeyIsPinnedAbove() {
        #expect(AppStorageKey.allCases.count == 34)
    }
}
