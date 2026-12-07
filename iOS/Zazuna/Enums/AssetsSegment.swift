//
//  AssetsSegment.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum AssetsSegment: String, CaseIterable, Identifiable {
    case assets
    case debts
    
    var id: String { rawValue }
    
    @MainActor
    var title: String {
        switch self {
        case .assets: L10n("Tab.assets")
        case .debts: L10n("Segment.debts")
        }
    }
    
    @MainActor
    var addTitle: String {
        switch self {
        case .assets: L10n("Assets.add")
        case .debts: L10n("Debts.add")
        }
    }
}
