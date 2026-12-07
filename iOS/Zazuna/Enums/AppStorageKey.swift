//
//  AppStorageKey.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum AppStorageKey: CaseIterable {
    // MARK: - User Settings
    case theme
    case haptics
    case language
    case accentColor
    case backgroundAnimation
    case backgroundIntensity
    case baseCurrency
    case entryCurrency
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
    
    // MARK: - App State
    case isPremium
    case premiumUntil
    case isTestPremium
    
    // MARK: - Account
    case installID
    case pendingPasswordAccount
    case pendingAppleNames
    case pendingSignUpName
    case serverLinks
    case cachedEntitlement
    case profileName
    case termsAcceptedAt
    case wipeRequested
    case ownerUserID
    case keptDataSince
    
    var key: String {
        switch self {
        case .theme: "theme"
        case .haptics: "isHapticsOn"
        case .language: "AppleLanguages"
        case .accentColor: "accentColor"
        case .backgroundAnimation: "isBackgroundAnimated"
        case .backgroundIntensity: "backgroundIntensity"
        case .baseCurrency: "baseCurrency"
        case .entryCurrency: "entryCurrency"
        case .paymentSort: "paymentSort"
        case .isGroupedByCategory: "isGroupedByCategory"
        case .costMode: "costMode"
        case .costPeriod: "costPeriod"
        case .paymentsSegment: "paymentsSegment"
        case .incomeSegment: "incomeSegment"
        case .assetsSegment: "assetsSegment"
        case .incomePeriod: "incomePeriod"
        case .trendsFirstMonth: "trendsFirstMonth"
        case .trendsLastMonth: "trendsLastMonth"
        case .exportExcluded: "exportExcluded"
        case .isPremium: "isPremium"
        case .premiumUntil: "premiumUntil"
        case .isTestPremium: "isTestPremium"
        case .installID: "installID"
        case .pendingPasswordAccount: "pendingPasswordAccount"
        case .pendingAppleNames: "pendingAppleNames"
        case .pendingSignUpName: "pendingSignUpName"
        case .serverLinks: "serverLinks"
        case .cachedEntitlement: "cachedEntitlement"
        case .profileName: "profileName"
        case .termsAcceptedAt: "termsAcceptedAt"
        case .wipeRequested: "wipeRequested"
        case .ownerUserID: "ownerUserID"
        case .keptDataSince: "keptDataSince"
        }
    }
    
    var isUserScoped: Bool {
        switch self {
        case .profileName, .termsAcceptedAt, .wipeRequested, .cachedEntitlement, .ownerUserID, .keptDataSince, .baseCurrency, .entryCurrency: true
        default: false
        }
    }
}
