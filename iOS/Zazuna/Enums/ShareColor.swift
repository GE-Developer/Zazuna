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
}
