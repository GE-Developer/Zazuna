//
//  AssetItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct AssetItem: Identifiable, Hashable {
    let asset: Asset
    let amount: MoneyStrings
    
    let convertedText: String?
    let ledger: LedgerLine?
    
    var id: UUID { asset.id }
    
    @MainActor
    var categoryTitle: String {
        asset.category.title
    }
    
    var noteLine: String? {
        let note = asset.note.split(whereSeparator: \.isNewline).joined(separator: " ")
        return note.isEmpty ? nil : note
    }
}
