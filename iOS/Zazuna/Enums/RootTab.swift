//
//  RootTab.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum RootTab: CaseIterable, Hashable {
    case trends
    case home
    case income
    case assets
    
    var shortcut: Character {
        switch self {
        case .trends: "1"
        case .home: "2"
        case .income: "3"
        case .assets: "4"
        }
    }
    
    @MainActor
    var title: String {
        switch self {
        case .trends: L10n("Tab.trends")
        case .home: L10n("Tab.home")
        case .income: L10n("Tab.income")
        case .assets: L10n("Tab.assets")
        }
    }
}
