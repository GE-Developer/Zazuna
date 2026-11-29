//
//  PaymentCategory.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct PaymentCategory: Identifiable, Hashable {
    var id = UUID()
    var customName: String?
    var preset: DefaultCategory?
    var kind: CategoryKind
    var sortOrder: Int
    var colorSlot: Int?
    
    @MainActor
    var title: String {
        customName ?? preset?.title ?? ""
    }
    
    var colorIndex: Int {
        preset?.colorIndex ?? colorSlot ?? customColorIndex
    }
    
    private var customColorIndex: Int {
        let presets = DefaultCategory.presets(for: kind).map(\.colorIndex)
        return ShareColor.slot(for: id, excluding: Set(presets + Self.reservedSlots(of: kind)))
    }
    
    static func resolvingColors(_ categories: [PaymentCategory]) -> [PaymentCategory] {
        var slots: [UUID: Int] = [:]
        
        for kind in CategoryKind.allCases {
            let ofKind = categories.filter { $0.kind == kind }.sorted(by: isOrdered)
            let reserved = Set(reservedSlots(of: kind))
            let usable = (0..<ShareColor.paletteSize).filter { !reserved.contains($0) }
            var used = Set(ofKind.compactMap(\.preset?.colorIndex))
            var overflow = 0
            
            for category in ofKind where category.preset == nil {
                if let slot = usable.first(where: { !used.contains($0) }) {
                    used.insert(slot)
                    slots[category.id] = slot
                } else {
                    slots[category.id] = usable[overflow % usable.count]
                    overflow += 1
                }
            }
        }
        
        return categories.map { category in
            var category = category
            category.colorSlot = slots[category.id]
            return category
        }
    }
    
    private static func reservedSlots(of kind: CategoryKind) -> [Int] {
        kind == .income ? [ShareColor.lossIndex] : []
    }
    
    private static func isOrdered(_ first: PaymentCategory, _ second: PaymentCategory) -> Bool {
        first.sortOrder == second.sortOrder ? first.id.uuidString < second.id.uuidString : first.sortOrder < second.sortOrder
    }
}
