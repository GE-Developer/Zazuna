//
//  CategorySeed.swift
//  Zazuna
//
//  Created by GE-Developer
//

import CoreData

enum CategorySeed {
    static let metadataKey = "ZazunaCategoriesSeeded"
    
    static func run(in context: NSManagedObjectContext) {
        for kind in CategoryKind.allCases {
            for (order, preset) in DefaultCategory.presets(for: kind).enumerated() {
                CategoryEntity(context: context).update(from: PaymentCategory(id: .preset(preset, kind: kind), preset: preset, kind: kind, sortOrder: order))
            }
        }
    }
}
