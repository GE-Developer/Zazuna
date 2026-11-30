//
//  AppStorageKey.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum AppStorageKey {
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
    case incomePeriod
    case trendsFirstMonth
    case trendsLastMonth
    case exportExcluded
    
    // MARK: - App State
    case isPremium
    case premiumUntil
    case isTestPremium
    case isStatusBarHidden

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
        case .incomePeriod: "incomePeriod"
        case .trendsFirstMonth: "trendsFirstMonth"
        case .trendsLastMonth: "trendsLastMonth"
        case .exportExcluded: "exportExcluded"
        case .isPremium: "isPremium"
        case .premiumUntil: "premiumUntil"
        case .isTestPremium: "isTestPremium"
        case .isStatusBarHidden: "isStatusBarHidden"
        }
    }
}
