//
//  ShareCalculator.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ShareCalculator {
    typealias Slice = (id: String, title: String, color: ShareColor, amount: Decimal)
    
    private let limit = ShareColor.paletteSize
    
    func shares(_ slices: [Slice], otherTitle: String, excluding: Set<Int> = []) -> [CostShare] {
        let positive = slices.filter { $0.amount > 0 }
        let named = sorted(positive.filter { $0.id != CostShare.otherID })
        let kept = positive.count > limit ? Array(named.prefix(limit - 1)) : named
        let rest = positive.filter { slice in !kept.contains { $0.id == slice.id } }
        let other: [Slice] = rest.isEmpty ? [] : [(
            id: CostShare.otherID,
            title: otherTitle,
            color: .category(index: nil),
            amount: rest.reduce(0) { $0 + $1.amount }
        )]
        
        return shares(inOrder: kept + other, excluding: excluding)
    }
    
    func shares(inOrder slices: [Slice], excluding: Set<Int> = []) -> [CostShare] {
        let total = slices.reduce(Decimal(0)) { $0 + $1.amount }
        let fractions = slices.map { total > 0 ? ($0.amount / total).double : 0 }
        let percents = roundedPercents(of: fractions)
        let colors = distinctColors(slices.map(\.color), excluding: excluding)
        
        return slices.indices.map { index in
            CostShare(
                id: slices[index].id,
                title: slices[index].title,
                color: colors[index],
                amount: slices[index].amount,
                fraction: fractions[index],
                percent: percents[index]
            )
        }
    }
    
    func sorted(_ slices: [Slice]) -> [Slice] {
        slices.sorted { first, second in
            guard first.amount == second.amount else { return first.amount > second.amount }
            
            let order = first.title.localizedStandardCompare(second.title)
            return order == .orderedSame ? first.id < second.id : order == .orderedAscending
        }
    }
    
    private func distinctColors(_ colors: [ShareColor], excluding: Set<Int>) -> [ShareColor] {
        let palette = (0..<ShareColor.paletteSize).filter { !excluding.contains($0) }
        let preferred = Set(colors.compactMap { slot(of: $0) })
        var used: Set<Int> = []
        
        return colors.map { color in
            guard let slot = slot(of: color) else { return color }
            
            let unclaimed = palette.first(where: { !used.contains($0) && !preferred.contains($0) })
            let unused = palette.first(where: { !used.contains($0) })
            let chosen = used.contains(slot) ? unclaimed ?? unused ?? slot : slot
            
            used.insert(chosen)
            return .category(index: chosen)
        }
    }
    
    private func slot(of color: ShareColor) -> Int? {
        guard case .category(let index?) = color, (0..<ShareColor.paletteSize).contains(index) else { return nil }
        return index
    }
    
    private func roundedPercents(of fractions: [Double]) -> [Int] {
        let exact = fractions.map { $0 * 100 }
        var result = exact.map { Int($0.rounded(.down)) }
        let remainders = exact.indices.map { exact[$0] - Double(result[$0]) }
        let missing = max(100 - result.reduce(0, +), 0)
        let order = exact.indices.sorted {
            remainders[$0] == remainders[$1] ? $0 < $1 : remainders[$0] > remainders[$1]
        }
        
        for index in order.prefix(missing) {
            result[index] += 1
        }
        
        return result
    }
}
