//
//  AssetEntryEntity + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

extension AssetEntryEntity {
    var entry: AssetEntry? {
        guard
            let id,
            let currencyCode,
            let assetID = asset?.id,
            let day = Calendar.zazuna.date(fromDay: day ?? "")
        else { return nil }
        
        return AssetEntry(
            id: id,
            assetID: assetID,
            kind: AssetEntryKind(rawValue: kind ?? "") ?? .expense,
            category: AssetEntryCategory(rawValue: category ?? "") ?? .other,
            amount: amount as Decimal? ?? 0,
            currencyCode: currencyCode,
            assetAmount: assetAmount as Decimal?,
            assetCode: assetCode,
            day: day,
            note: note ?? "",
            createdAt: createdAt ?? day
        )
    }
    
    func update(from entry: AssetEntry, asset: AssetEntity) {
        id = entry.id
        kind = entry.kind.rawValue
        category = entry.category.rawValue
        amount = entry.amount as NSDecimalNumber
        currencyCode = entry.currencyCode
        assetAmount = entry.assetAmount.map { $0 as NSDecimalNumber }
        assetCode = entry.assetCode
        day = Calendar.zazuna.dayString(from: entry.day)
        note = entry.note
        createdAt = entry.createdAt
        self.asset = asset
    }
}
