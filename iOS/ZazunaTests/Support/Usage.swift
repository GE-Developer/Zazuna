//
//  Usage.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import CoreData
import Foundation

@MainActor
struct Usage {
    let url: URL
    let defaults: UserDefaults
    let stack: CoreDataStack
    let purchases: PurchaseManager
    let currency: CurrencyManager
    let categories: CategoryStore
    let payments: PaymentStore
    let spends: SpendStore
    let incomes: SpendStore
    let plans: IncomePlanStore
    let assets: AssetStore
    let entries: AssetEntryStore
    let goals: GoalStore
    let moves: GoalMoveStore
    let debts: DebtStore
    let balance: BalanceStore
    let balanceService: BalanceService
    let balanceSettings: BalanceSettings
    let chats: AssistantStore
    let router: AppRouter
    let network = NetworkMonitor()
    let profile: ProfileManager
    let importHistory = ImportHistoryStore(url: nil)
    let ai: AIManager
    let costs: CostSettings
    let sorting: SortSettings
    let goalService: GoalService
    let planService: IncomePlanService
    
    static let today = Fixture.day("2026-11-28")
    static let now = Fixture.moment("2026-11-28", 15)
    nonisolated static let baseCode = "RUB"
    
    init(url: URL? = nil, relaunching origin: Usage? = nil, aiClient: AIClient = .silent, refreshPlan: @escaping @MainActor () async -> Void = {}, saveConsent: @escaping @MainActor (Bool) async throws -> Void = { _ in }) throws {
        let url = try url ?? origin?.url ?? Self.newURL()
        let defaults = origin?.defaults ?? TestPlace.defaults()
        self.url = url
        self.defaults = defaults
        stack = CoreDataStack(storeURL: url, seedsCategories: true)
        purchases = origin?.purchases ?? PurchaseManager(defaults: defaults)
        currency = try origin?.currency ?? Self.currency()
        categories = CategoryStore(stack: stack)
        payments = PaymentStore(stack: stack, purchases: purchases)
        spends = SpendStore(stack: stack)
        incomes = SpendStore(stack: stack, kind: .income)
        plans = IncomePlanStore(stack: stack, incomes: incomes)
        assets = AssetStore(stack: stack, purchases: purchases)
        entries = AssetEntryStore(stack: stack, assetStore: assets)
        goals = GoalStore(stack: stack, purchases: purchases)
        moves = GoalMoveStore(stack: stack, goalStore: goals, incomes: incomes)
        debts = DebtStore(stack: stack, purchases: purchases)
        balance = BalanceStore(stack: stack)
        balanceService = BalanceService(store: balance, payments: payments, spends: spends, incomes: incomes, currency: currency)
        balanceSettings = BalanceSettings(defaults: defaults)
        chats = AssistantStore(stack: stack)
        router = AppRouter(payments: payments, assets: assets, goals: goals, debts: debts, entries: entries, purchases: purchases, currency: currency, defaults: defaults)
        profile = ProfileManager(defaults: defaults)
        ai = AIManager(client: aiClient, purchases: purchases, categories: categories, defaults: defaults, refreshPlan: refreshPlan, saveConsent: saveConsent)
        costs = CostSettings(defaults: defaults)
        sorting = SortSettings(defaults: defaults)
        goalService = GoalService(incomes: incomes, goals: goals, moves: moves, exchange: Fixture.exchange)
        planService = IncomePlanService(plans: plans, incomes: incomes, calendar: Fixture.calendar, goals: goalService) {
            SpendCalculator().snapshot(of: $0, baseCode: Self.baseCode, convert: Self.toBase)
        }
    }
    
    nonisolated static func toBase(_ amount: Decimal, _ code: String) -> Decimal? {
        code == baseCode ? amount : Fixture.rates.convert(amount, from: code, to: baseCode)
    }
    
    nonisolated static func rounded(_ amount: Decimal) -> Decimal {
        var amount = amount
        var result = Decimal()
        NSDecimalRound(&result, &amount, 2, .plain)
        return result
    }
    
    static func premium() throws -> Usage {
        let usage = try Usage()
        usage.purchases.testTier = .premium
        return usage
    }
    
    static func withAI(
        _ server: AIServer,
        refreshPlan: @escaping @MainActor () async -> Void = {},
        saveConsent: @escaping @MainActor (Bool) async throws -> Void = { _ in }
    ) throws -> Usage {
        let usage = try Usage(aiClient: server.client, refreshPlan: refreshPlan, saveConsent: saveConsent)
        usage.purchases.testTier = .premium
        return usage
    }
    
    static func inSession() throws -> Usage {
        let usage = try Usage()
        usage.router.startSession()
        return usage
    }
    
    static func newURL() throws -> URL {
        try TestPlace.folder().appending(path: "Usage.sqlite")
    }
    
    static func currency(base: String = Usage.baseCode) throws -> CurrencyManager {
        let defaults = TestPlace.defaults()
        defaults.set(base, forKey: AppStorageKey.baseCurrency.key)
        let cacheURL = try TestPlace.folder().appending(path: "ExchangeRates.json")
        try JSONEncoder().encode(Fixture.rates).write(to: cacheURL)
        return CurrencyManager(defaults: defaults, cacheURL: cacheURL)
    }
    
    func dependencies(at now: Date = Usage.now) -> AppDependencies {
        AppDependencies(
            stack: stack,
            payments: payments,
            spends: spends,
            incomes: incomes,
            categories: categories,
            plans: plans,
            assets: assets,
            entries: entries,
            goals: goals,
            moves: moves,
            debts: debts,
            balance: balance,
            balanceService: balanceService,
            balanceSettings: balanceSettings,
            chats: chats,
            currency: currency,
            purchases: purchases,
            router: router,
            network: network,
            profile: profile,
            importHistory: importHistory,
            ai: ai,
            costs: costs,
            sorting: sorting,
            defaults: defaults,
            clock: { now }
        )
    }
    
    func run<Value>(at now: Date = Usage.now, _ body: () throws -> Value) rethrows -> Value {
        try AppDependencies.$scoped.withValue(dependencies(at: now), operation: body)
    }
    
    func run<Value>(at now: Date = Usage.now, _ body: () async throws -> Value) async rethrows -> Value {
        try await AppDependencies.$scoped.withValue(dependencies(at: now), operation: body)
    }
    
    func reopened() throws -> Usage {
        try Usage(relaunching: self)
    }
    
    func month(_ day: String) -> FlowMonth? {
        let start = Fixture.calendar.dateInterval(of: .month, for: Fixture.day(day))?.start
        return history().first { $0.start == start }
    }
    
    func history() -> [FlowMonth] {
        CashflowCalculator(calendar: Fixture.calendar).months(
            payments: payments.payments,
            spends: spends.allSpends(),
            incomes: incomes.allSpends(),
            categories: categories.categories,
            today: Self.today,
            baseCode: Self.baseCode,
            convert: Self.toBase
        )
    }
    
    func spend(_ amount: Decimal, on day: String, code: String = "RUB", note: String = "", kind: JournalKind = .spending, createdAt: Date? = nil) throws -> Spend {
        var record = Fixture.record(kind, amount, on: day, code: code, note: note)
        record.createdAt = createdAt ?? record.createdAt
        let spend = SpendCalculator().snapshot(
            of: record,
            baseCode: Self.baseCode,
            convert: Self.toBase
        )
        try (kind == .income ? incomes : spends).save(spend)
        return spend
    }
    
    func payment(_ name: String, _ amount: Decimal, kind: PaymentKind = .subscription, code: String = "RUB",
                 cycle: BillingCycle = .monthly, first: String, last: String? = nil, minutesAgo: Double = 0) throws -> Payment {
        var payment = Fixture.payment(name: name, kind: kind, amount: amount, code: code, cycle: cycle, first: first, last: last)
        payment.createdAt = Fixture.moment("2026-01-01", 12 - minutesAgo / 60)
        try payments.save(payment)
        return payment
    }
    
    func goal(_ name: String, target: Decimal? = nil, saved: Decimal? = nil, code: String = "RUB",
              deadline: String? = nil, completed: String? = nil, minutesAgo: Double = 0) throws -> Goal {
        var goal = Goal(name: name, currencyCode: code, target: target)
        goal.deadline = deadline.map { Fixture.day($0) }
        goal.completedAt = completed.map { Fixture.day($0) }
        goal.createdAt = Fixture.moment("2026-01-01", 12 - minutesAgo / 60)
        let deposit = saved.map { GoalMove(goalID: goal.id, amount: $0, currencyCode: code, day: Fixture.day("2026-11-01")) }
        try goals.save(goal, initial: deposit)
        return goal
    }
    
    func debt(_ name: String, _ amount: Decimal, kind: DebtKind = .borrowed, repaid: Decimal? = nil, code: String = "RUB",
              due: String? = nil, minutesAgo: Double = 0) throws -> Debt {
        var debt = Debt(name: name, kind: kind, category: .preferred(for: kind), amount: amount, currencyCode: code)
        debt.dueDate = due.map { Fixture.day($0) }
        debt.createdAt = Fixture.moment("2026-01-01", 12 - minutesAgo / 60)
        let repayment = repaid.map { DebtPayment(debtID: debt.id, amount: $0, currencyCode: code, day: Fixture.day("2026-11-01")) }
        try debts.save(debt, initial: repayment)
        return debt
    }
    
    func asset(_ name: String, _ amount: Decimal? = nil, category: AssetCategory = .realEstate, minutesAgo: Double = 0) throws -> Asset {
        var asset = Asset(name: name, amount: amount, currencyCode: "RUB", category: category)
        asset.createdAt = Fixture.moment("2026-01-01", 12 - minutesAgo / 60)
        try assets.save(asset)
        return asset
    }
    
    func balanceService(currency: CurrencyManager) -> BalanceService {
        BalanceService(store: balance, payments: payments, spends: spends, incomes: incomes, currency: currency)
    }
    
    func balanceKeeper(service: BalanceService) -> BalanceKeeper {
        BalanceKeeper(store: balance, service: service, payments: payments, spends: spends, incomes: incomes)
    }
}
