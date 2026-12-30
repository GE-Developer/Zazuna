//
//  GoalMoveStore.swift
//  Zazuna
//
//  Created by GE-Developer
//

import CoreData

@MainActor
@Observable
final class GoalMoveStore {
    @ObservationIgnored private var cached: (key: Int, value: MoveCache)?
    
    var allMoves: [GoalMove] {
        let open = Set(goalStore.goals.map(\.id))
        return cache.all.filter { open.contains($0.goalID) }
    }
    
    var revision: Int {
        ownRevision + incomes.revision + goalStore.revision
    }
    
    private var ownRevision = 0
    
    private var cache: MoveCache {
        let key = revision
        if let cached, cached.key == key { return cached.value }
        
        let entities = Log.store.attempt("Goal moves not loaded") { try stack.fetch(GoalMoveEntity.self, sortedBy: newestFirst) }
        let moves = entities?.compactMap(\.move) ?? []
        let value = MoveCache(
            all: moves,
            byGoal: Dictionary(grouping: moves, by: \.goalID),
            byIncome: Dictionary(grouping: moves.filter { $0.incomeID != nil }) { $0.incomeID ?? $0.id }
        )
        
        cached = (key: key, value: value)
        return value
    }
    
    private var newestFirst: [NSSortDescriptor] {
        [
            NSSortDescriptor(key: #keyPath(GoalMoveEntity.day), ascending: false),
            NSSortDescriptor(key: #keyPath(GoalMoveEntity.createdAt), ascending: false)
        ]
    }
    
    private let stack: CoreDataStack
    private let goalStore: GoalStore
    private let incomes: SpendStore
    private let conversion = ConversionCalculator()
    
    init(stack: CoreDataStack = .shared, goalStore: GoalStore = .shared, incomes: SpendStore = .incomes) {
        self.stack = stack
        self.goalStore = goalStore
        self.incomes = incomes
        stack.observeChanges { [weak self] in self?.refresh() }
    }
    
    func moves(of goalID: UUID) -> [GoalMove] {
        guard goalStore.goal(id: goalID) != nil else { return [] }
        return cache.byGoal[goalID] ?? []
    }
    
    func storedCount(of goalID: UUID) -> Int {
        cache.byGoal[goalID]?.count ?? 0
    }
    
    func parts(ofIncome id: UUID) -> [GoalMove] {
        cache.byIncome[id] ?? []
    }
    
    func openParts(ofIncome id: UUID) -> [GoalMove] {
        parts(ofIncome: id).filter { goalStore.goal(id: $0.goalID) != nil }
    }
    
    func move(id: UUID) -> GoalMove? {
        guard let move = cache.all.first(where: { $0.id == id }), goalStore.goal(id: move.goalID) != nil else { return nil }
        return move
    }
    
    func save(_ move: GoalMove) throws {
        guard let goal = try stack.first(GoalEntity.self, id: move.goalID) else {
            throw CocoaError(.validationMissingMandatoryProperty)
        }
        
        let entity = try stack.first(GoalMoveEntity.self, id: move.id) ?? GoalMoveEntity(context: stack.context)
        entity.update(from: move, goal: goal)
        try stack.save()
        refresh()
    }
    
    func delete(_ move: GoalMove) throws {
        guard try stack.delete(GoalMoveEntity.self, id: move.id) else { return }
        refresh()
    }
    
    func stage(
        _ shares: [GoalShare],
        income entity: SpendEntity,
        spend: Spend,
        editable: Set<UUID>,
        exchange: ConversionCalculator.Exchange
    ) throws {
        let existing = (entity.goalMoves as? Set<GoalMoveEntity>) ?? []
        let wanted = Dictionary(shares.filter { $0.amount > 0 }.map { ($0.goalID, $0.amount) }) { first, _ in first }
        var kept: Set<UUID> = []
        
        for move in existing {
            guard let goal = move.goal, let goalID = goal.id else {
                stack.context.delete(move)
                continue
            }
            
            if editable.contains(goalID) {
                guard let amount = wanted[goalID], !kept.contains(goalID) else {
                    stack.context.delete(move)
                    continue
                }
                
                kept.insert(goalID)
                stagePart(move, goal: goal, amount: amount, spend: spend, exchange: exchange)
            } else {
                let amount = move.amount as Decimal? ?? 0
                let code = move.currencyCode ?? spend.currencyCode
                let converted = conversion.snapshot(of: amount, from: code, to: spend.currencyCode, exchange: exchange) ?? amount
                stagePart(move, goal: goal, amount: converted, spend: spend, exchange: exchange)
            }
        }
        
        for (goalID, amount) in wanted where editable.contains(goalID) && !kept.contains(goalID) {
            guard let goal = try stack.first(GoalEntity.self, id: goalID) else { continue }
            
            let move = GoalMoveEntity(context: stack.context)
            move.id = .incomePart(income: spend.id, goal: goalID)
            move.kind = GoalMoveKind.deposit.rawValue
            move.createdAt = AppDependencies.now
            move.goal = goal
            move.income = entity
            stagePart(move, goal: goal, amount: amount, spend: spend, exchange: exchange)
        }
    }
    
    func refresh() {
        cached = nil
        ownRevision += 1
    }
    
    private func stagePart(
        _ move: GoalMoveEntity,
        goal: GoalEntity,
        amount: Decimal,
        spend: Spend,
        exchange: ConversionCalculator.Exchange
    ) {
        let code = goal.currencyCode ?? spend.currencyCode
        let isRepriced = move.amount as Decimal? != amount
            || move.currencyCode != spend.currencyCode
            || move.goalCode != code
            || move.goalAmount == nil
        
        move.amount = amount as NSDecimalNumber
        move.currencyCode = spend.currencyCode
        move.day = Calendar.zazuna.dayString(from: spend.day)
        
        guard isRepriced else { return }
        
        move.goalCode = code
        move.goalAmount = conversion.snapshot(of: amount, from: spend.currencyCode, to: code, exchange: exchange).map { $0 as NSDecimalNumber }
    }
}

// MARK: - Shared
extension GoalMoveStore {
    static var shared: GoalMoveStore {
        AppDependencies.scoped?.moves ?? live
    }
    
    private static let live = GoalMoveStore()
}

// MARK: - Cache
extension GoalMoveStore {
    private struct MoveCache {
        let all: [GoalMove]
        let byGoal: [UUID: [GoalMove]]
        let byIncome: [UUID: [GoalMove]]
    }
}
