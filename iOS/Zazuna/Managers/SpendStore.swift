//
//  SpendStore.swift
//  Zazuna
//
//  Created by GE-Developer
//

import CoreData

@MainActor
@Observable
final class SpendStore {
    @ObservationIgnored private var cachedMonths: [Date]?
    @ObservationIgnored private var cachedJournalMonths: [Date]?
    @ObservationIgnored private var cachedRecent: [Spend]?
    @ObservationIgnored private var cachedSpends: [String: [Spend]] = [:]
    @ObservationIgnored private var cachedPlanned: [Spend]?
    @ObservationIgnored private var cachedPlans: [UUID: [Spend]] = [:]
    @ObservationIgnored private var cachedCount: Int?
    
    var hasSpends: Bool {
        !months.isEmpty
    }
    
    var months: [Date] {
        _ = revision
        if let cachedMonths { return cachedMonths }
        
        let months = months(where: kindPredicate)
        cachedMonths = months
        return months
    }
    
    var journalMonths: [Date] {
        _ = revision
        if let cachedJournalMonths { return cachedJournalMonths }
        
        let months = months(where: Self.predicate(of: kind, and: NSPredicate(format: "%K == nil", planKey)))
        cachedJournalMonths = months
        return months
    }
    
    private(set) var revision = 0
    private(set) var saveCount = 0
    private(set) var lastSaved: Spend?
    private(set) var lastAdded: Spend?
    
    private var calendar: Calendar {
        .zazuna
    }
    
    private var kindPredicate: NSPredicate {
        Self.predicate(of: kind)
    }
    
    let kind: JournalKind
    let stack: CoreDataStack
    
    private let dayKey = #keyPath(SpendEntity.day)
    private let planKey = #keyPath(SpendEntity.plan)
    private let planIDKey = "plan.id"
    private let searchLimit = 200
    private let recentLimit = 200
    private let chunkSize = 50
    
    init(stack: CoreDataStack = .shared, kind: JournalKind = .spending) {
        self.stack = stack
        self.kind = kind
        stack.observeChanges { [weak self] in self?.refresh() }
    }
}

// MARK: - Reading
extension SpendStore {
    func months(including extra: [Date]) -> [Date] {
        Set(extra + months).sorted(by: >)
    }
    
    func spends(inMonthOf date: Date) -> [Spend] {
        _ = revision
        
        guard let range = monthRange(of: date) else { return [] }
        if let cached = cachedSpends[range.start] { return cached }
        
        let spends = fetch(NSPredicate(format: "%K >= %@ AND %K < %@", dayKey, range.start, dayKey, range.end))
        cachedSpends[range.start] = spends
        return spends
    }
    
    func recentSpends() -> [Spend] {
        _ = revision
        if let cachedRecent { return cachedRecent }
        
        let spends = fetch(NSPredicate(value: true), limit: recentLimit)
        cachedRecent = spends
        return spends
    }
    
    func planned() -> [Spend] {
        _ = revision
        if let cachedPlanned { return cachedPlanned }
        
        let spends = fetch(NSPredicate(format: "%K != nil", planKey))
        cachedPlanned = spends
        return spends
    }
    
    func spends(ofPlan id: UUID) -> [Spend] {
        _ = revision
        if let cached = cachedPlans[id] { return cached }
        
        let spends = fetch(NSPredicate(format: "%K == %@", planIDKey, id as NSUUID))
        cachedPlans[id] = spends
        return spends
    }
    
    func spend(id: UUID) -> Spend? {
        _ = revision
        return (try? entity(id: id))?.spend
    }
    
    func spends(ids: [UUID]) -> [Spend] {
        _ = revision
        guard !ids.isEmpty else { return [] }
        return fetch(NSPredicate(format: "id IN %@", ids.map { $0 as NSUUID }))
    }
    
    func load(since day: String? = nil) async throws -> [Spend] {
        let kind = kind
        
        return try await stack.read { context in
            let predicate = Self.predicate(of: kind, and: day.map { Self.predicate(since: $0) })
            return try Self.spends(in: context, where: predicate, limit: 0)
        }
    }
    
    func loadSearch(_ text: String, categoryIDs: [UUID]) async throws -> [Spend] {
        let kind = kind
        let limit = searchLimit
        
        return try await stack.read { context in
            let predicate = Self.predicate(of: kind, and: Self.predicate(matching: text, categoryIDs: categoryIDs))
            return try Self.spends(in: context, where: predicate, limit: limit)
        }
    }
    
    func count() -> Int {
        _ = revision
        if let cachedCount { return cachedCount }
        
        let count = Log.store.attempt("Journal not loaded") { try stack.count(of: SpendEntity.self, predicate: kindPredicate) } ?? 0
        cachedCount = count
        return count
    }
    
    private func months(where predicate: NSPredicate) -> [Date] {
        let days: [String] = Log.store.attempt("Journal not loaded") {
            try stack.distinctValues(of: dayKey, in: SpendEntity.self, predicate: predicate)
        } ?? []
        
        return Set(days.map { $0.prefix(7) })
            .compactMap { calendar.date(fromDay: "\($0)-01") }
            .sorted(by: >)
    }
    
    private func monthRange(of date: Date) -> (start: String, end: String)? {
        guard let month = calendar.dateInterval(of: .month, for: date) else { return nil }
        return (calendar.dayString(from: month.start), calendar.dayString(from: month.end))
    }
    
    private func entity(id: UUID) throws -> SpendEntity? {
        try entities(NSPredicate(format: "id == %@", id as NSUUID), limit: 1).first
    }
    
    private func fetch(_ predicate: NSPredicate, limit: Int = 0) -> [Spend] {
        Log.store.attempt("Journal not loaded") {
            try Self.spends(in: stack.context, where: Self.predicate(of: kind, and: predicate), limit: limit)
        } ?? []
    }
    
    private func entities(_ predicate: NSPredicate, limit: Int) throws -> [SpendEntity] {
        try stack.fetch(SpendEntity.self, predicate: Self.predicate(of: kind, and: predicate), sortedBy: [], limit: limit)
    }
    
    nonisolated private static func spends(in context: NSManagedObjectContext, where predicate: NSPredicate?, limit: Int) throws -> [Spend] {
        let request = NSFetchRequest<SpendEntity>(entityName: String(describing: SpendEntity.self))
        request.predicate = predicate
        request.sortDescriptors = [
            NSSortDescriptor(key: #keyPath(SpendEntity.day), ascending: false),
            NSSortDescriptor(key: #keyPath(SpendEntity.createdAt), ascending: false)
        ]
        request.fetchLimit = limit
        request.returnsObjectsAsFaults = false
        request.relationshipKeyPathsForPrefetching = [#keyPath(SpendEntity.category), #keyPath(SpendEntity.plan)]
        return try context.fetch(request).compactMap(\.spend)
    }
    
    nonisolated private static func predicate(of kind: JournalKind, and extra: NSPredicate? = nil) -> NSPredicate {
        let ofKind = NSPredicate(format: "%K == %@", #keyPath(SpendEntity.kind), kind.rawValue)
        guard let extra else { return ofKind }
        return NSCompoundPredicate(andPredicateWithSubpredicates: [ofKind, extra])
    }
    
    nonisolated private static func predicate(since day: String) -> NSPredicate {
        NSPredicate(format: "%K >= %@", #keyPath(SpendEntity.day), day)
    }
    
    nonisolated private static func predicate(matching text: String, categoryIDs: [UUID]) -> NSPredicate {
        NSPredicate(
            format: "%K == nil AND (%K CONTAINS[cd] %@ OR %K IN %@)",
            #keyPath(SpendEntity.plan), #keyPath(SpendEntity.note), text, "category.id", categoryIDs
        )
    }
}

// MARK: - Writing
extension SpendStore {
    func save(_ spend: Spend) throws {
        try save(spend) { _, _ in }
    }
    
    func save(_ spend: Spend, attaching extra: (SpendEntity, Spend) throws -> Void) throws {
        var spend = spend
        spend.kind = kind
        
        let category = try spend.categoryID.flatMap { try stack.first(CategoryEntity.self, id: $0) }
        let plan = try spend.planID.flatMap { try stack.first(IncomePlanEntity.self, id: $0) }
        let existing = try entity(id: spend.id)
        
        try stack.save {
            let entity = existing ?? SpendEntity(context: stack.context)
            entity.update(from: spend, category: category, plan: plan)
            try extra(entity, spend)
        }
        
        lastSaved = spend
        saveCount += 1
        refresh()
        
        if existing == nil {
            lastAdded = spend
        }
    }
    
    func insert(_ spends: [Spend], saved: ([UUID]) -> Void) async throws {
        guard !spends.isEmpty else { return }
        defer { refresh() }
        
        try await stack.saveInChunks(spends, size: chunkSize) { chunk in
            try saved(insertNew(chunk))
        }
    }
    
    func update(ids: [UUID], _ change: (Spend) -> Spend) async throws {
        guard !ids.isEmpty else { return }
        defer { refresh() }
        
        try await stack.saveInChunks(ids, size: chunkSize) { chunk in
            try stack.save {
                for entity in try entities(NSPredicate(format: "id IN %@", chunk.map { $0 as NSUUID }), limit: 0) {
                    guard let spend = entity.spend.map({ change($0) }) else { continue }
                    let category = try spend.categoryID.flatMap { try stack.first(CategoryEntity.self, id: $0) }
                    entity.update(from: spend, category: category, plan: entity.plan)
                }
            }
        }
    }
    
    func stageDeletion(ids: [UUID]) throws {
        guard !ids.isEmpty else { return }
        try entities(NSPredicate(format: "id IN %@", ids.map { $0 as NSUUID }), limit: 0).forEach { stack.context.delete($0) }
    }
    
    func stageMove(_ spends: [Spend]) throws {
        for spend in spends {
            try entity(id: spend.id)?.planDay = spend.planDay
        }
    }
    
    func delete(_ spend: Spend, attaching extra: () throws -> Void) throws {
        guard let entity = try entity(id: spend.id) else { return }
        
        try stack.save {
            stack.context.delete(entity)
            try extra()
        }
        
        refresh()
    }
    
    func refresh() {
        cachedMonths = nil
        cachedJournalMonths = nil
        cachedSpends = [:]
        cachedPlanned = nil
        cachedPlans = [:]
        cachedRecent = nil
        cachedCount = nil
        revision += 1
    }
    
    private func insertNew(_ spends: [Spend]) throws -> [UUID] {
        let ids = spends.map { $0.id as NSUUID }
        let existing = try stack.fetch(SpendEntity.self, predicate: NSPredicate(format: "id IN %@", ids), sortedBy: [])
        var taken = Set(existing.compactMap(\.id))
        var categories: [UUID: CategoryEntity] = [:]
        var inserted: [UUID] = []
        
        try stack.save {
            for var spend in spends where !taken.contains(spend.id) {
                spend.kind = kind
                let category: CategoryEntity? = try spend.categoryID.flatMap { id in
                    if let cached = categories[id] { return cached }
                    let found = try stack.first(CategoryEntity.self, id: id)
                    categories[id] = found
                    return found
                }
                SpendEntity(context: stack.context).update(from: spend, category: category, plan: nil)
                taken.insert(spend.id)
                inserted.append(spend.id)
            }
        }
        
        return inserted
    }
}

// MARK: - Shared
extension SpendStore {
    static var shared: SpendStore {
        AppDependencies.scoped?.spends ?? live
    }
    
    static var incomes: SpendStore {
        AppDependencies.scoped?.incomes ?? liveIncomes
    }
    
    private static let live = SpendStore()
    private static let liveIncomes = SpendStore(kind: .income)
    
    static func store(for kind: JournalKind) -> SpendStore {
        switch kind {
        case .spending: shared
        case .income: incomes
        }
    }
}
