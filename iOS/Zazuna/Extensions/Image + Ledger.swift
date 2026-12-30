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
        case .expense: minusCircle
        case .income: plusCircle
        }
    }
    
    func entry(_ category: AssetEntryCategory) -> Image {
        switch category {
        case .rent: key
        case .compensation: refund
        case .rides: Image(systemName: "steeringwheel")
        case .interest: percent
        case .dividends: pieChart
        case .coupons: ticket
        case .staking: Image(systemName: "square.stack.3d.up")
        case .sale: tag
        case .revenue: trendLine
        case .cleaning: sparkles
        case .utilities: bolt
        case .repairs: hammer
        case .supplies: box
        case .taxes: document
        case .insurance: shield
        case .mortgage: bank
        case .fuel: Image(systemName: "fuelpump")
        case .service: tools
        case .wash: drop
        case .parking: parking
        case .fines: warningSign
        case .purchases: cart
        case .salaries: people
        case .ads: Image(systemName: "megaphone")
        case .fees: card
        case .maintenance: Image(systemName: "wrench.adjustable")
        case .storage: Image(systemName: "archivebox")
        case .other: ellipsisCircle
        }
    }
}
