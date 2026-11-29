//
//  SampleDataTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import CoreData
import Foundation
import Testing

@MainActor
struct SampleDataTests {
    private let today = Fixture.day("2026-11-29")
    
    private func filledStack() -> CoreDataStack {
        let stack = CoreDataStack(storeURL: URL(filePath: "/dev/null"), upgrades: DataUpgrade.allCases)
        SampleData.fill(in: stack, today: today)
        return stack
    }
    
    private func rows(_ entity: String, in stack: CoreDataStack) throws -> [NSManagedObject] {
        try stack.context.fetch(NSFetchRequest<NSManagedObject>(entityName: entity))
    }
    
    @Test func filledBaseLooksLikeAYearOfRealUse() throws {
        let stack = filledStack()
        let payments = PaymentStore(stack: stack)
        let spends = SpendStore(stack: stack)
        let incomes = SpendStore(stack: stack, kind: .income)
        let plans = IncomePlanStore(stack: stack, incomes: incomes)
        let assets = AssetStore(stack: stack)
        let goals = GoalStore(stack: stack)
        
        #expect(try stack.count(of: PaymentEntity.self) == 19)
        #expect(spends.allSpends().count > 200)
        #expect(spends.months.count == 14)
        #expect(incomes.allSpends().count > 50)
        #expect(plans.plans.count == 4)
        #expect(try stack.count(of: AssetEntity.self) == 6)
        #expect(try stack.count(of: GoalEntity.self) == 4)
        #expect(!payments.payments.isEmpty)
        #expect(!assets.assets.isEmpty)
        #expect(goals.hasGoals)
    }
    
    @Test func everythingIsInDollarsAndNothingIsInTheFuture() throws {
        let stack = filledStack()
        let spends = SpendStore(stack: stack).allSpends() + SpendStore(stack: stack, kind: .income).allSpends()
        let codes = Set(spends.map(\.currencyCode))
        
        #expect(codes.isSubset(of: ["USD", "EUR"]))
        #expect(spends.allSatisfy { $0.day <= today })
        #expect(spends.allSatisfy { $0.baseCode == "USD" && $0.baseAmount != nil })
        #expect(try rows("SpendEntity", in: stack).allSatisfy { $0.value(forKey: "id") != nil })
    }
    
    @Test func goalPartsNeverExceedTheirIncome() throws {
        let stack = filledStack()
        let incomes = SpendStore(stack: stack, kind: .income)
        let goals = GoalStore(stack: stack)
        let moves = GoalMoveStore(stack: stack, goalStore: goals, incomes: incomes)
        let salary = try #require(IncomePlanStore(stack: stack, incomes: incomes).plans.first { $0.name == "Salary" })
        
        for income in incomes.allSpends() {
            let parts = moves.parts(ofIncome: income.id).reduce(Decimal(0)) { $0 + $1.amount }
            #expect(parts <= income.amount)
        }
        
        #expect(salary.goalSplits.values.sorted() == [300, 400])
        #expect(try rows("GoalMoveEntity", in: stack).count > 20)
    }
    
    @Test func storeWithRecordsIsLeftAlone() throws {
        let stack = CoreDataStack(storeURL: URL(filePath: "/dev/null"), upgrades: DataUpgrade.allCases)
        try SpendStore(stack: stack).save(Fixture.record(.spending, 120, on: "2026-11-20"))
        
        SampleData.fill(in: stack, today: today)
        
        #expect(try stack.count(of: SpendEntity.self) == 1)
        #expect(try stack.count(of: PaymentEntity.self) == 0)
    }
    
    @Test func deletedDataDoesNotComeBack() throws {
        let stack = filledStack()
        
        for entity in ["PaymentEntity", "SpendEntity", "IncomePlanEntity", "AssetEntity", "GoalEntity"] {
            try rows(entity, in: stack).forEach(stack.context.delete)
        }
        try stack.save()
        
        SampleData.fill(in: stack, today: today)
        
        #expect(try stack.count(of: PaymentEntity.self) == 0)
        #expect(try stack.count(of: SpendEntity.self) == 0)
    }
    
    @Test func assetsAndRecordsHaveDistinctCreationTimes() throws {
        let stack = filledStack()
        let assets = try rows("AssetEntity", in: stack).compactMap { $0.value(forKey: "createdAt") as? Date }
        let spends = try rows("SpendEntity", in: stack).compactMap { $0.value(forKey: "createdAt") as? Date }
        
        #expect(Set(assets).count == assets.count)
        #expect(Set(spends).count == spends.count)
    }
    
    @Test func secondInstallDoesNothing() throws {
        let stack = filledStack()
        let count = try stack.count(of: SpendEntity.self)
        
        SampleData.fill(in: stack, today: today)
        
        #expect(try stack.count(of: SpendEntity.self) == count)
    }
}
