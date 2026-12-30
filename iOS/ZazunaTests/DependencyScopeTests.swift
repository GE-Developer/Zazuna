//
//  DependencyScopeTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
@Suite(.timeLimit(.minutes(5)))
struct DependencyScopeTests {
    @Test func everySharedObjectIsTheUsagesOwnInsideRun() throws {
        let usage = try Usage()
        
        usage.run {
            #expect(CoreDataStack.shared === usage.stack)
            #expect(PaymentStore.shared === usage.payments)
            #expect(SpendStore.shared === usage.spends)
            #expect(SpendStore.incomes === usage.incomes)
            #expect(SpendStore.store(for: .income) === usage.incomes)
            #expect(CategoryStore.shared === usage.categories)
            #expect(IncomePlanStore.shared === usage.plans)
            #expect(AssetStore.shared === usage.assets)
            #expect(AssetEntryStore.shared === usage.entries)
            #expect(GoalStore.shared === usage.goals)
            #expect(GoalMoveStore.shared === usage.moves)
            #expect(DebtStore.shared === usage.debts)
            #expect(BalanceStore.shared === usage.balance)
            #expect(BalanceService.shared === usage.balanceService)
            #expect(BalanceSettings.shared === usage.balanceSettings)
            #expect(AssistantStore.shared === usage.chats)
            #expect(CurrencyManager.shared === usage.currency)
            #expect(PurchaseManager.shared === usage.purchases)
            #expect(AppRouter.shared === usage.router)
            #expect(NetworkMonitor.shared === usage.network)
            #expect(ProfileManager.shared === usage.profile)
            #expect(ImportHistoryStore.shared === usage.importHistory)
            #expect(AIManager.shared === usage.ai)
            #expect(CostSettings.shared === usage.costs)
            #expect(SortSettings.shared === usage.sorting)
            #expect(AppDependencies.defaults === usage.defaults)
        }
        
        #expect(AppDependencies.scoped == nil)
    }
    
    @Test func twoUsagesDoNotSeeEachOther() throws {
        let first = try Usage()
        let second = try Usage()
        try first.payments.save(Fixture.payment(name: "Netflix"))
        
        #expect(first.run { PaymentStore.shared.payments.map { $0.name } } == ["Netflix"])
        #expect(second.run { PaymentStore.shared.payments.isEmpty })
    }
    
    @Test func innerRunWinsAndOuterComesBack() throws {
        let outer = try Usage()
        let inner = try Usage()
        
        outer.run {
            #expect(PaymentStore.shared === outer.payments)
            
            inner.run {
                #expect(PaymentStore.shared === inner.payments)
            }
            
            #expect(PaymentStore.shared === outer.payments)
        }
        
        #expect(AppDependencies.scoped == nil)
    }
    
    @Test func interleavedTasksKeepTheirOwnScope() async throws {
        let first = ownPaymentsCheck(try Usage().dependencies())
        let second = ownPaymentsCheck(try Usage().dependencies())
        
        #expect(await first.value)
        #expect(await second.value)
    }
    
    @Test func taskStartedInsideRunInheritsTheScope() async throws {
        let usage = try Usage()
        let payments = usage.payments
        let task = usage.run { Task { PaymentStore.shared === payments } }
        
        #expect(await task.value)
    }
    
    @Test func detachedTaskHasNoScope() async throws {
        let usage = try Usage()
        let task = usage.run { Task.detached { AppDependencies.scoped == nil } }
        
        #expect(await task.value)
    }
    
    @Test func clockFollowsTheRun() throws {
        let usage = try Usage()
        let morning = Fixture.moment("2026-12-01", 9)
        
        #expect(usage.run { AppDependencies.now } == Usage.now)
        #expect(usage.run(at: morning) { AppDependencies.now } == morning)
    }
    
    @Test func reopenedIsARelaunch() throws {
        let usage = try Usage()
        usage.purchases.testTier = .premium
        usage.router.segment = .bills
        usage.costs.period = .year
        
        let reopened = try usage.reopened()
        let other = try Usage()
        
        #expect(reopened.purchases === usage.purchases)
        #expect(reopened.purchases.isPremium)
        #expect(reopened.router.segment == .bills)
        #expect(reopened.costs.period == .year)
        #expect(reopened.currency === usage.currency)
        #expect(!other.purchases.isPremium)
        #expect(other.router.segment == .subscriptions)
        #expect(other.costs.period == .month)
    }
    
    @Test func viewModelReadsItsUsage() throws {
        let usage = try Usage()
        let empty = try Usage()
        try usage.debts.save(Debt(name: "Телефон", amount: 30_000, currencyCode: "RUB"))
        
        #expect(usage.run { DebtListViewModel().hasDebts })
        #expect(empty.run { !DebtListViewModel().hasDebts })
    }
    
    @Test func changeRunnerWorksWithoutUIKit() {
        let runner = ChangeRunner()
        
        #expect(runner.run {})
        #expect(!runner.isShowingError)
        
        let isSaved = runner.run { throw StoreFailure.unavailable }
        
        #expect(!isSaved)
        #expect(runner.isShowingError)
    }
    
    @Test func closureKeepsTheCurrencyOfItsRun() throws {
        let usage = try Usage()
        let conversion = usage.run { AmountConversion() }
        
        #expect(conversion.baseCode == "RUB")
        #expect(conversion.convert(10, "RUB") == 10)
        #expect(conversion.convert(10, "USD") == 900)
    }
    
    private func ownPaymentsCheck(_ dependencies: AppDependencies) -> Task<Bool, Never> {
        Task {
            await AppDependencies.$scoped.withValue(dependencies) {
                await Task.yield()
                return PaymentStore.shared === dependencies.payments
            }
        }
    }
}
