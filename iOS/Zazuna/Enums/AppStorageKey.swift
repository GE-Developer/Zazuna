//
//  AppStorageKey.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum AppStorageKey: String, CaseIterable {
    // MARK: - User Settings
    case theme
    case haptics = "isHapticsOn"
    case language = "AppleLanguages"
    case accentColor
    case backgroundAnimation = "isBackgroundAnimated"
    case backgroundIntensity
    case baseCurrency
    case entryCurrency
    case balance = "isBalanceOn"
    case paymentSort
    case isGroupedByCategory
    case costMode
    case costPeriod
    case paymentsSegment
    case incomeSegment
    case assetsSegment
    case incomePeriod
    case trendsFirstMonth
    case trendsLastMonth
    case exportExcluded
    case assistantShown
    case aiConsent
    
    // MARK: - App State
    case testTier
    
    // MARK: - Account
    case installID
    case pendingPasswordAccount
    case pendingAppleNames
    case pendingSignUpName
    case serverLinks
    case cachedGrant
    case profileName
    case termsAcceptedAt
    case wipeRequested
    case ownerUserID
    case keptDataSince
    
    var key: String {
        rawValue
    }
    
    var isUserScoped: Bool {
        switch self {
        case .profileName, .termsAcceptedAt, .wipeRequested, .cachedGrant, .ownerUserID, .keptDataSince, .baseCurrency, .entryCurrency, .balance, .assistantShown, .aiConsent: true
        default: false
        }
    }
}
