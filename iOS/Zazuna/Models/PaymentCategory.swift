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
    
    @MainActor
    static var noCategoryTitle: String {
        L10n("Payments.Section.noCategory")
    }
    
    var colorIndex: Int {
        preset?.colorIndex ?? colorSlot ?? 0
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
}
