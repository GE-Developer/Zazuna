//
//  ShareColor.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum ShareColor: Hashable {
    case payment(hex: String?)
    case category(index: Int?)
    case income
    case outflow
    case tone(GlowTone)
    
    static let paletteSize = 12
    static let lossIndex = 7
    
    static let goalExcluded: Set<Int> = [2, 5, lossIndex]
    
    static func asset(_ category: AssetCategory) -> ShareColor {
        .category(index: category.colorIndex)
    }
    
    static func goal(_ order: Int) -> ShareColor {
        let slots = (0..<paletteSize).filter { !goalExcluded.contains($0) }
        return .category(index: slots[max(order, 0) % slots.count])
    }
    
    static func slot(for id: UUID, excluding taken: Set<Int>) -> Int {
        let free = (0..<paletteSize).filter { !taken.contains($0) }
        let slots = free.isEmpty ? Array(0..<paletteSize) : free
        let hash = withUnsafeBytes(of: id.uuid) { $0.reduce(0) { $0 + Int($1) } }
        return slots[hash % slots.count]
    }
}
