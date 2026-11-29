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
        
        let months = months(where: NSCompoundPredicate(andPredicateWithSubpredicates: [kindPredicate, NSPredicate(format: "%K == nil", planKey)]))
        cachedJournalMonths = months
        return months
    }
    
    private(set) var revision = 0
    private(set) var saveCount = 0
    private(set) var lastSaved: Spend?
    private(set) var lastAdded: Spend?
    
    @ObservationIgnored private var cachedMonths: [Date]?
    @ObservationIgnored private var cachedJournalMonths: [Date]?
    @ObservationIgnored private var cachedAll: [Spend]?
    @ObservationIgnored private var cachedSearch: (key: String, spends: [Spend])?
    @ObservationIgnored private var cachedSpends: [String: [Spend]] = [:]
    @ObservationIgnored private var cachedPlanned: [Spend]?
    @ObservationIgnored private var cachedPlans: [UUID: [Spend]] = [:]
    
    private var calendar: Calendar {
        .zazuna
    }
    
    private var newestFirst: [NSSortDescriptor] {
        [
            NSSortDescriptor(key: dayKey, ascending: false),
            NSSortDescriptor(key: #keyPath(SpendEntity.createdAt), ascending: false)
        ]
    }
    
    private var kindPredicate: NSPredicate {
        NSPredicate(format: "%K == %@", kindKey, kind.rawValue)
    }
    
    static let shared = SpendStore()
    static let incomes = SpendStore(kind: .income)
    
    let kind: JournalKind
    
    private let stack: CoreDataStack
    private let dayKey = #keyPath(SpendEntity.day)
    private let kindKey = #keyPath(SpendEntity.kind)
    private let planKey = #keyPath(SpendEntity.plan)
    private let categoryIDKey = "category.id"
    private let planIDKey = "plan.id"
    private let searchLimit = 200
    
    init(stack: CoreDataStack = .shared, kind: JournalKind = .spending) {
        self.stack = stack
        self.kind = kind
        stack.observeChanges { [weak self] in self?.refresh() }
    }
    
    static func store(for kind: JournalKind) -> SpendStore {
        switch kind {
        case .spending: shared
        case .income: incomes
        }
    }
    
    func months(including extra: [Date]) -> [Date] {
        Set(extra + months).sorted(by: >)
    }
    
    func allSpends() -> [Spend] {
        _ = revision
        if let cachedAll { return cachedAll }
        
        let spends = fetch(NSPredicate(value: true))
        cachedAll = spends
        return spends
    }
    
    func spends(inMonthOf date: Date) -> [Spend] {
        _ = revision
        
        guard let range = monthRange(of: date) else { return [] }
        if let cached = cachedSpends[range.start] { return cached }
        
        let spends = fetch(NSPredicate(format: "%K >= %@ AND %K < %@", dayKey, range.start, dayKey, range.end))
        cachedSpends[range.start] = spends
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
    
    func search(_ text: String, categoryIDs: [UUID]) -> [Spend] {
        _ = revision
        
        let key = ([text] + categoryIDs.map(\.uuidString)).joined(separator: "|")
        if let cachedSearch, cachedSearch.key == key { return cachedSearch.spends }
        
        let predicate = NSPredicate(
            format: "%K == nil AND (%K CONTAINS[cd] %@ OR %K IN %@)",
            planKey, #keyPath(SpendEntity.note), text, categoryIDKey, categoryIDs
        )
        let spends = fetch(predicate, limit: searchLimit)
        
        cachedSearch = (key: key, spends: spends)
        return spends
    }
    
    func spend(id: UUID) -> Spend? {
        _ = revision
        return (try? entity(id: id))?.spend
    }
    
    func save(_ spend: Spend) throws {
        try save(spend) { _, _ in }
    }
    
    func save(_ spend: Spend, attaching extra: (SpendEntity, Spend) throws -> Void) throws {
        var spend = spend
        spend.kind = kind
        
        let category = try spend.categoryID.flatMap { try stack.first(CategoryEntity.self, id: $0) }
        let plan = try spend.planID.flatMap { try stack.first(IncomePlanEntity.self, id: $0) }
        let existing = try entity(id: spend.id)
        let entity = existing ?? SpendEntity(context: stack.context)
        
        entity.update(from: spend, category: category, plan: plan)
        
        do {
            try extra(entity, spend)
        } catch {
            stack.context.rollback()
            throw error
        }
        
        try stack.save()
        lastSaved = spend
        saveCount += 1
        refresh()
        
        if existing == nil {
            lastAdded = spend
        }
    }
    
    func move(_ spends: [Spend]) throws {
        for spend in spends {
            try entity(id: spend.id)?.planDay = spend.planDay
        }
        
        try stack.save()
        refresh()
    }
    
    func delete(_ spend: Spend) throws {
        guard let entity = try entity(id: spend.id) else { return }
        
        stack.context.delete(entity)
        try stack.save()
        refresh()
    }
    
    func refresh() {
        cachedMonths = nil
        cachedJournalMonths = nil
        cachedSpends = [:]
        cachedPlanned = nil
        cachedPlans = [:]
        cachedSearch = nil
        cachedAll = nil
        revision += 1
    }
    
    private func months(where predicate: NSPredicate) -> [Date] {
        let days = (try? stack.distinctValues(of: dayKey, in: SpendEntity.self, predicate: predicate)) ?? []
        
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
        let entities = try? entities(predicate, limit: limit)
        return entities?.compactMap(\.spend) ?? []
    }
    
    private func entities(_ predicate: NSPredicate, limit: Int) throws -> [SpendEntity] {
        let scoped = NSCompoundPredicate(andPredicateWithSubpredicates: [kindPredicate, predicate])
        return try stack.fetch(SpendEntity.self, predicate: scoped, sortedBy: newestFirst, limit: limit)
    }
}
