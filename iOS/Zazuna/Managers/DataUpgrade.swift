//
//  DataUpgrade.swift
//  Zazuna
//
//  Created by GE-Developer
//

import CoreData

enum DataUpgrade: Int, CaseIterable {
    case seedCategories = 1
    
    static let metadataKey = "ZazunaDataVersion"
    
    func run(in context: NSManagedObjectContext) throws {
        switch self {
        case .seedCategories: try seedCategories(in: context)
        }
    }
    
    private func seedCategories(in context: NSManagedObjectContext) throws {
        let request = NSFetchRequest<CategoryEntity>(entityName: "CategoryEntity")
        let stored = Set(try context.fetch(request).compactMap(\.kind))
        
        for kind in CategoryKind.allCases where !stored.contains(kind.rawValue) {
            for (order, preset) in DefaultCategory.presets(for: kind).enumerated() {
                CategoryEntity(context: context).update(from: PaymentCategory(id: .preset(preset, kind: kind), preset: preset, kind: kind, sortOrder: order))
            }
        }
    }
}
