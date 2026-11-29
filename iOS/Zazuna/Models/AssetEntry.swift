//
//  AssetEntry.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct AssetEntry: Identifiable, Hashable, Convertible {
    var id = UUID()
    var assetID: UUID
    var kind = AssetEntryKind.expense
    var category = AssetEntryCategory.other
    var amount: Decimal = 0
    var currencyCode: String
    var assetAmount: Decimal?
    var assetCode: String?
    var day = Calendar.zazuna.startOfDay(for: .now)
    var note = ""
    var createdAt = Date.now
    
    var snapshotAmount: Decimal? {
        assetAmount
    }
    
    var snapshotCode: String? {
        assetCode
    }
    
    var choice: LedgerChoice {
        LedgerChoice(kind: kind, category: category)
    }
}
