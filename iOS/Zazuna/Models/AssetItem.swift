//
//  AssetItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct AssetItem: Identifiable, Hashable {
    var id: UUID { asset.id }
    
    @MainActor
    var categoryTitle: String {
        asset.category.title
    }
    
    var noteLine: String? {
        let note = asset.note.singleLine
        return note.isEmpty ? nil : note
    }
    
    let asset: Asset
    let amount: MoneyStrings
    
    let convertedText: String?
    let ledger: LedgerLine?
}
