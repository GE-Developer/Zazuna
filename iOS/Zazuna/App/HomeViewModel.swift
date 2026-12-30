//
//  HomeViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class HomeViewModel {
    var trendsTitle: String {
        RootTab.trends.title
    }
    
    var homeTitle: String {
        RootTab.home.title
    }
    
    var incomeTitle: String {
        RootTab.income.title
    }
    
    var assetsTitle: String {
        RootTab.assets.title
    }
    
    var addTitle: String {
        if router.ledgerAsset != nil { return L10n("Ledger.add.expense") }
        
        return switch router.selectedTab {
        case .trends: JournalKind.spending.addTitle
        case .home: router.segment.addTitle
        case .income: router.incomeSegment.addTitle
        case .assets: router.assetsSegment.addTitle
        }
    }
    
    var hasSecondCommand: Bool {
        router.selectedTab != .home || router.segment != .spends
    }
    
    var secondTitle: String {
        if router.ledgerAsset != nil { return L10n("Ledger.add.income") }
        return (router.selectedTab == .trends ? JournalKind.income : JournalKind.spending).addTitle
    }
    
    private let router = AppRouter.shared
}
