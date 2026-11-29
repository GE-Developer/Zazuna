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
            var taken = ofKind.compactMap { $0.preset?.colorIndex ?? $0.colorSlot }
            
            for category in ofKind where category.preset == nil && category.colorSlot == nil {
                let slot = nextSlot(for: kind, taken: taken)
                taken.append(slot)
                slots[category.id] = slot
            }
        }
        
        return categories.map { category in
            var category = category
            category.colorSlot = category.preset == nil ? category.colorSlot ?? slots[category.id] : nil
            return category
        }
    }
    
    static func nextSlot(for kind: CategoryKind, taken: [Int]) -> Int {
        let reserved = Set(reservedSlots(of: kind))
        let usable = (0..<ShareColor.paletteSize).filter { !reserved.contains($0) }
        let counts = Dictionary(taken.map { ($0, 1) }, uniquingKeysWith: +)
        return usable.min { (counts[$0] ?? 0, $0) < (counts[$1] ?? 0, $1) } ?? 0
    }
    
    private static func reservedSlots(of kind: CategoryKind) -> [Int] {
        kind == .income ? [ShareColor.lossIndex] : []
    }
    
    private static func isOrdered(_ first: PaymentCategory, _ second: PaymentCategory) -> Bool {
        first.sortOrder == second.sortOrder ? first.id.uuidString < second.id.uuidString : first.sortOrder < second.sortOrder
    }
}
