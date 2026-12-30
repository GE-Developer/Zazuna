//
//  BalanceStore.swift
//  Zazuna
//
//  Created by GE-Developer
//

import CoreData

@MainActor
@Observable
final class BalanceStore {
    var hasRecords: Bool {
        !records.isEmpty
    }
    
    var start: BalanceRecord? {
        records.first
    }
    
    private(set) var records: [BalanceRecord] = []
    private(set) var shifts: [BalanceShift] = []
    private(set) var revision = 0
    
    private let stack: CoreDataStack
    
    init(stack: CoreDataStack = .shared) {
        self.stack = stack
        refresh()
        stack.observeChanges { [weak self] in self?.refresh() }
    }
    
    func record(id: UUID) -> BalanceRecord? {
        records.first { $0.id == id }
    }
    
    func isStart(_ record: BalanceRecord) -> Bool {
        start?.id == record.id
    }
    
    func save(_ record: BalanceRecord) throws {
        let entity = try stack.first(BalanceEntity.self, id: record.id) ?? BalanceEntity(context: stack.context)
        entity.update(from: record)
        try stack.save()
        try reload()
    }
    
    func delete(_ record: BalanceRecord) throws {
        guard try stack.delete(BalanceEntity.self, id: record.id) else { return }
        try reload()
    }
    
    func stage(_ shifts: [BalanceShift]) throws {
        for shift in shifts {
            let entity = try stack.first(BalanceEntity.self, id: shift.record.id) ?? BalanceEntity(context: stack.context)
            entity.update(from: shift)
        }
    }
    
    func stage(_ shifts: [BalanceShift], replacing item: UUID) throws {
        try stage([item: shifts])
    }
    
    func stage(_ kept: [UUID: [BalanceShift]]) throws {
        guard !kept.isEmpty else { return }
        
        let shifts = kept.values.flatMap { $0 }
        let ids = Set<UUID?>(shifts.map { $0.record.id })
        let stored = try stack.fetch(BalanceEntity.self, predicate: NSPredicate(format: "deletedItem IN %@", kept.keys.map { $0 as NSUUID }), sortedBy: [])
        
        for entity in stored where !ids.contains(entity.id) {
            stack.context.delete(entity)
        }
        
        try stage(shifts)
    }
    
    func refresh() {
        Log.store.attempt("Balance not loaded") { try reload() }
    }
    
    private func reload() throws {
        let entities = try stack.fetch(BalanceEntity.self, sortedBy: #keyPath(BalanceEntity.createdAt))
        records = entities.filter { $0.deletedItem == nil }.compactMap { $0.record }.sorted { BalanceRecord.isOrdered($0, $1) }
        shifts = entities.compactMap { $0.shift }
        revision += 1
    }
}

// MARK: - Shared
extension BalanceStore {
    static var shared: BalanceStore {
        AppDependencies.scoped?.balance ?? live
    }
    
    private static let live = BalanceStore()
}
