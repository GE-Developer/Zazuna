//
//  Image + Ledger.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

extension SystemImage {
    func entryKind(_ kind: AssetEntryKind) -> Image {
        switch kind {
        case .expense: Image(systemName: "minus.circle")
        case .income: Image(systemName: "plus.circle")
        }
    }
    
    func entry(_ category: AssetEntryCategory) -> Image {
        switch category {
        case .rent: Image(systemName: "key")
        case .compensation: Image(systemName: "arrow.uturn.backward.circle")
        case .rides: Image(systemName: "steeringwheel")
        case .interest: Image(systemName: "percent")
        case .dividends: Image(systemName: "chart.pie")
        case .coupons: Image(systemName: "ticket")
        case .staking: Image(systemName: "square.stack.3d.up")
        case .sale: Image(systemName: "tag")
        case .revenue: Image(systemName: "chart.line.uptrend.xyaxis")
        case .cleaning: Image(systemName: "sparkles")
        case .utilities: Image(systemName: "bolt")
        case .repairs: Image(systemName: "hammer")
        case .supplies: Image(systemName: "shippingbox")
        case .taxes: Image(systemName: "doc.text")
        case .insurance: Image(systemName: "shield")
        case .mortgage: Image(systemName: "building.columns")
        case .fuel: Image(systemName: "fuelpump")
        case .service: Image(systemName: "wrench.and.screwdriver")
        case .wash: Image(systemName: "drop")
        case .parking: Image(systemName: "parkingsign")
        case .fines: Image(systemName: "exclamationmark.triangle")
        case .purchases: Image(systemName: "cart")
        case .salaries: Image(systemName: "person.2")
        case .ads: Image(systemName: "megaphone")
        case .fees: Image(systemName: "creditcard")
        case .maintenance: Image(systemName: "wrench.adjustable")
        case .storage: Image(systemName: "archivebox")
        case .other: Image(systemName: "ellipsis.circle")
        }
    }
}
