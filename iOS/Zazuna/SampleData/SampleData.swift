//
//  SampleData.swift
//  Zazuna
//
//  Created by GE-Developer
//

import CoreData
import Foundation

@MainActor
enum SampleData {
    private static let metadataKey = "ZazunaSampleData"
    
    static func fillIfEmpty(in stack: CoreDataStack = .shared) {
        fill(in: stack, today: .now)
    }
    
    static func fill(in stack: CoreDataStack, today: Date) {
        guard stack.isReady, markFilled(stack), isEmpty(stack) else { return }
        
        SampleDataBuilder(context: stack.context, today: today).build()
        try? stack.save()
    }
    
    private static func markFilled(_ stack: CoreDataStack) -> Bool {
        guard
            let coordinator = stack.context.persistentStoreCoordinator,
            let store = coordinator.persistentStores.first,
            !store.isReadOnly
        else { return false }
        
        var metadata = coordinator.metadata(for: store)
        guard metadata[metadataKey] == nil else { return false }
        
        metadata[metadataKey] = true
        coordinator.setMetadata(metadata, for: store)
        return true
    }
    
    private static func isEmpty(_ stack: CoreDataStack) -> Bool {
        let counts = [
            try? stack.count(of: PaymentEntity.self),
            try? stack.count(of: SpendEntity.self),
            try? stack.count(of: IncomePlanEntity.self),
            try? stack.count(of: AssetEntity.self),
            try? stack.count(of: GoalEntity.self)
        ]
        
        return counts.allSatisfy { $0 == 0 }
    }
}
