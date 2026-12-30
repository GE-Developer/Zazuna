//
//  AssetCalculator.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct AssetCalculator {
    typealias Conversion = TotalsCalculator.Conversion
    
    func summary(of assets: [Asset], convert: Conversion) -> CostSummary {
        let values = values(of: assets, convert: convert)
        
        return CostSummary(
            amount: values.reduce(0) { $0 + $1.amount },
            excludedCount: assets.filter { $0.amount != nil }.count - values.count
        )
    }
    
    func values(of assets: [Asset], convert: Conversion) -> [(asset: Asset, amount: Decimal)] {
        assets
            .compactMap { asset in
                asset.amount.flatMap { convert($0, asset.currencyCode) }.map { (asset: asset, amount: $0) }
            }
            .sorted {
                $0.amount == $1.amount ? isOrdered($0.asset, $1.asset) : $0.amount > $1.amount
            }
    }
    
    func sorted(_ assets: [Asset], convert: Conversion) -> [Asset] {
        let valued = values(of: assets, convert: convert).map(\.asset)
        let known = Set(valued.map(\.id))
        return valued + assets.filter { !known.contains($0.id) }.sorted { isOrdered($0, $1) }
    }
    
    private func isOrdered(_ first: Asset, _ second: Asset) -> Bool {
        first.name.localizedStandardCompare(second.name) == .orderedAscending
    }
}
