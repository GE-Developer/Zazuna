//
//  IncomeStoreTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import CoreData
import Foundation
import Testing

@MainActor
struct JournalIsolationTests {
    private let stack = memoryStack()
    
    private func stores(_ kind: JournalKind) -> (own: SpendStore, other: SpendStore) {
        let other: JournalKind = kind == .spending ? .income : .spending
        return (SpendStore(stack: stack, kind: kind), SpendStore(stack: stack, kind: other))
    }
    
    @Test(arguments: JournalKind.allCases)
    func everyQuerySeesOnlyItsOwnKind(kind: JournalKind) throws {
        let (own, other) = stores(kind)
        let categories = CategoryStore(stack: stack)
        let shared = try categories.add(name: "Общая", kind: kind.categoryKind)
        let mine = Fixture.record(kind, on: "2026-03-05", note: "Кофе")
        let foreign = Fixture.record(other.kind, on: "2026-04-05", note: "Кофе")
        let tagged = Fixture.record(other.kind, on: "2026-03-07", note: "Такси", categoryID: shared)
        try own.save(mine)
        try other.save(foreign)
        try other.save(tagged)
        
        #expect(own.hasSpends)
        #expect(own.months == Fixture.days("2026-03-01"))
        #expect(other.months == Fixture.days("2026-04-01", "2026-03-01"))
        #expect(own.spends(inMonthOf: Fixture.day("2026-03-10")).map(\.id) == [mine.id])
        #expect(own.spends(inMonthOf: Fixture.day("2026-04-10")).isEmpty)
        #expect(own.search("кофе", categoryIDs: [shared]).map(\.id) == [mine.id])
        #expect(Set(other.search("кофе", categoryIDs: [shared]).map(\.id)) == [foreign.id, tagged.id])
        #expect(own.allSpends().map(\.id) == [mine.id])
        #expect(own.spend(id: foreign.id) == nil)
        #expect(own.spend(id: mine.id)?.kind == kind)
        #expect(other.spend(id: mine.id) == nil)
    }
    
    @Test(arguments: JournalKind.allCases)
    func deletingThroughTheOtherStoreLeavesTheRecord(kind: JournalKind) throws {
        let (own, other) = stores(kind)
        let mine = Fixture.record(kind, on: "2026-03-05")
        try own.save(mine)
        try other.delete(mine)
        
        #expect(own.spend(id: mine.id) != nil)
        #expect(own.allSpends().count == 1)
    }
    
    @Test(arguments: JournalKind.allCases)
    func storeSavesOnlyItsOwnKind(kind: JournalKind) throws {
        let (own, other) = stores(kind)
        let stranger = Fixture.record(other.kind, on: "2026-03-05")
        try own.save(stranger)
        
        #expect(own.spend(id: stranger.id)?.kind == kind)
        #expect(other.allSpends().isEmpty)
        #expect(own.lastAdded?.kind == kind)
    }
    
    @Test func rowWithDefaultKindIsReadAsSpending() throws {
        let fresh = SpendEntity(context: stack.context)
        fresh.id = UUID()
        fresh.day = "2026-03-05"
        fresh.currencyCode = "RUB"
        fresh.amount = NSDecimalNumber(value: 500)
        try stack.save()
        
        let spending = SpendStore(stack: stack)
        let income = SpendStore(stack: stack, kind: .income)
        let id = try #require(fresh.id)
        
        #expect(fresh.kind == JournalKind.spending.rawValue)
        #expect(spending.months == Fixture.days("2026-03-01"))
        #expect(spending.spend(id: id)?.kind == .spending)
        #expect(income.months.isEmpty)
        #expect(income.spend(id: id) == nil)
    }
}

@MainActor
struct IncomePlanStoreTests {
    private let stack = memoryStack()
    
    private func stores() -> (plans: IncomePlanStore, incomes: SpendStore) {
        let incomes = SpendStore(stack: stack, kind: .income)
        return (IncomePlanStore(stack: stack, incomes: incomes), incomes)
    }
    
    @Test func planSurvivesAReloadWithAllFields() throws {
        let categories = CategoryStore(stack: stack)
        let work = try categories.add(name: "Работа", kind: .income)
        var plan = Fixture.plan(amount: nil, cycle: .biweekly, paused: "2026-11-20", skipped: ["2026-11-05", "2026-10-05"])
        plan.pauses.insert(PausePeriod(start: Fixture.day("2026-10-01"), end: Fixture.day("2026-10-15")), at: 0)
        plan.categoryID = work
        plan.note = "Аванс"
        try stores().plans.save(plan)
        
        let loaded = try #require(IncomePlanStore(stack: stack, incomes: SpendStore(stack: stack, kind: .income)).plan(id: plan.id))
        
        #expect(loaded.name == "Зарплата")
        #expect(loaded.amount == nil)
        #expect(loaded.currencyCode == "RUB")
        #expect(loaded.cycle == .biweekly)
        #expect(loaded.firstDate == Fixture.day("2026-09-05"))
        #expect(loaded.categoryID == work)
        #expect(loaded.note == "Аванс")
        #expect(loaded.isArchived)
        #expect(loaded.pauses == plan.pauses)
        #expect(loaded.skippedDays == ["2026-10-05", "2026-11-05"])
    }
    
    @Test func newPlansGoLastAndEditingKeepsTheOrder() throws {
        let (plans, _) = stores()
        var first = Fixture.plan("Зарплата")
        let second = Fixture.plan("Аванс", order: 7)
        try plans.save(first)
        try plans.save(second)
        first.amount = 95_000
        try plans.save(first)
        
        #expect(plans.plans.map(\.name) == ["Зарплата", "Аванс"])
        #expect(plans.plans.map(\.sortOrder) == [0, 1])
        #expect(plans.plans.first?.amount == 95_000)
    }
    
    @Test func receiptKeepsItsPlanAndPlannedDay() throws {
        let (plans, incomes) = stores()
        let plan = Fixture.plan()
        try plans.save(plan)
        let early = Fixture.record(.income, 90_000, on: "2026-10-31", plan: plan, planDay: "2026-11-05", planAmount: 85_000)
        try incomes.save(early)
        
        let loaded = try #require(incomes.spend(id: early.id))
        
        #expect(loaded.planID == plan.id)
        #expect(loaded.planDay == "2026-11-05")
        #expect(loaded.planAmount == 85_000)
        #expect(incomes.spends(ofPlan: plan.id).map(\.id) == [early.id])
        #expect(incomes.planned().map(\.id) == [early.id])
        #expect(incomes.spends(inMonthOf: Fixture.day("2026-10-15")).map(\.id) == [early.id])
    }
    
    @Test func receiptOfAMissingPlanIsSavedWithoutALink() throws {
        let (_, incomes) = stores()
        let ghost = Fixture.plan()
        let record = Fixture.record(.income, on: "2026-11-05", plan: ghost, planDay: "2026-11-05", planAmount: 100)
        try incomes.save(record)
        
        #expect(incomes.spend(id: record.id)?.planID == nil)
        #expect(incomes.spend(id: record.id)?.planDay == nil)
        #expect(incomes.spend(id: record.id)?.planAmount == nil)
    }
    
    @Test func deletingAPlanKeepsItsIncomeWithoutTheLink() throws {
        let (plans, incomes) = stores()
        let plan = Fixture.plan()
        let other = Fixture.plan("Аванс")
        try plans.save(plan)
        try plans.save(other)
        let received = Fixture.record(.income, 90_000, on: "2026-11-05", plan: plan, planDay: "2026-11-05")
        let kept = Fixture.record(.income, 40_000, on: "2026-11-20", plan: other, planDay: "2026-11-20")
        try incomes.save(received)
        try incomes.save(kept)
        
        #expect(incomes.spends(ofPlan: plan.id).map(\.id) == [received.id])
        #expect(incomes.planned().count == 2)
        
        try plans.delete(plan)
        let unlinked = try #require(incomes.spend(id: received.id))
        
        #expect(plans.plans.map(\.id) == [other.id])
        #expect(unlinked.planID == nil)
        #expect(unlinked.planDay == nil)
        #expect(unlinked.amount == 90_000)
        #expect(incomes.spends(ofPlan: plan.id).isEmpty)
        #expect(incomes.spend(id: kept.id)?.planID == other.id)
        #expect(incomes.planned().map(\.id) == [kept.id])
    }
}

@MainActor
struct IncomeCategoryTests {
    @Test func incomePresetsAreTheAgreedOnesWithUniqueStoredNames() {
        #expect(DefaultCategory.presets(for: .income) == [.salary, .bonus, .sideJob, .presents, .cashback, .interest, .refunds, .sales])
        #expect(Set(DefaultCategory.allCases.map(\.rawValue)).count == DefaultCategory.allCases.count)
        #expect(JournalKind.income.categoryKind == .income)
        #expect(JournalKind.spending.categoryKind == .spending)
    }
    
    @Test func incomeColorsUseTheirSlotsAndAvoidTheRedOne() {
        let slots = DefaultCategory.presets(for: .income).map(\.colorIndex)
        
        #expect(slots == [2, 4, 0, 11, 3, 9, 6, 10])
        #expect(!slots.contains(7))
    }
    
    @Test func recordIgnoresACategoryOfTheOtherKind() {
        let calculator = SpendCalculator()
        let groceries = PaymentCategory(preset: .groceries, kind: .spending, sortOrder: 0)
        let salary = PaymentCategory(preset: .salary, kind: .income, sortOrder: 0)
        let categories = [groceries, salary]
        
        #expect(calculator.category(of: Fixture.record(.income, categoryID: salary.id), in: categories) == salary)
        #expect(calculator.category(of: Fixture.record(.income, categoryID: groceries.id), in: categories) == nil)
        #expect(calculator.category(of: Fixture.record(.spending, categoryID: salary.id), in: categories) == nil)
        #expect(calculator.category(of: Fixture.record(.spending, categoryID: groceries.id), in: categories) == groceries)
    }
}

@MainActor
struct IncomePlanServiceTests {
    private let stack = memoryStack()
    private let today = Fixture.day("2026-11-27")
    private let schedule = IncomeScheduleCalculator(calendar: Fixture.calendar)
    
    private func make() -> (service: IncomePlanService, plans: IncomePlanStore, incomes: SpendStore) {
        let incomes = SpendStore(stack: stack, kind: .income)
        let plans = IncomePlanStore(stack: stack, incomes: incomes)
        let service = IncomePlanService(plans: plans, incomes: incomes, calendar: Fixture.calendar) {
            SpendCalculator().snapshot(of: $0, baseCode: "RUB", convert: Fixture.sameCurrency)
        }
        return (service, plans, incomes)
    }
    
    private func open(_ plans: IncomePlanStore, _ incomes: SpendStore) -> [ExpectedIncome] {
        schedule.expected(of: plans.plans, received: incomes.planned(), today: today)
    }
    
    @Test func receivingAKnownAmountSavesItAndClosesTheDay() throws {
        let (service, plans, incomes) = make()
        try plans.save(Fixture.plan(amount: 40_000, first: "2026-09-20"))
        let expectation = try #require(open(plans, incomes).first)
        guard case .ready(let receipt) = service.outcome(for: expectation, today: today) else {
            Issue.record("A known amount must not open the form")
            return
        }
        try service.record(receipt)
        
        #expect(incomes.allSpends().map(\.amount) == [40_000])
        #expect(incomes.allSpends().first?.planDay == "2026-11-20")
        #expect(incomes.allSpends().first?.baseAmount == 40_000)
        #expect(open(plans, incomes).isEmpty)
    }
    
    @Test func receivingWithoutAmountOpensTheFormAndSavesNothing() throws {
        let (service, plans, incomes) = make()
        let plan = Fixture.plan("Фриланс", amount: nil, first: "2026-11-02")
        try plans.save(plan)
        let expectation = ExpectedIncome(plan: plan, date: Fixture.day("2026-11-02"))
        
        guard case .needsAmount(let draft) = service.outcome(for: expectation, today: today) else {
            Issue.record("An unknown amount must open the form")
            return
        }
        
        #expect(draft.planID == plan.id)
        #expect(draft.planDay == "2026-11-02")
        #expect(draft.amount == 0)
        #expect(incomes.allSpends().isEmpty)
        #expect(open(plans, incomes).map(\.day) == ["2026-11-02"])
    }
    
    @Test func receivingUsesTheStoredPlanNotAStaleCopy() throws {
        let (service, plans, _) = make()
        let stale = Fixture.plan(amount: 40_000, first: "2026-09-20")
        var stored = stale
        stored.amount = nil
        try plans.save(stored)
        
        guard case .needsAmount = service.outcome(for: ExpectedIncome(plan: stale, date: Fixture.day("2026-11-20")), today: today) else {
            Issue.record("The stored plan has no amount")
            return
        }
    }
    
    @Test func savingANewScheduleMovesItsReceipts() throws {
        let (service, plans, incomes) = make()
        let plan = Fixture.plan(first: "2026-09-05")
        try plans.save(plan)
        for day in ["2026-10-05", "2026-11-05"] {
            try incomes.save(Fixture.record(.income, 90_000, on: day, plan: plan, planDay: day, planAmount: 90_000))
        }
        var edited = try #require(plans.plan(id: plan.id))
        edited.firstDate = Fixture.day("2026-09-10")
        try service.save(edited)
        
        #expect(Set(incomes.spends(ofPlan: plan.id).compactMap(\.planDay)) == ["2026-10-10", "2026-11-10"])
        #expect(open(plans, incomes).isEmpty)
    }
    
    @Test func savingTheSameScheduleLeavesReceiptsAlone() throws {
        let (service, plans, incomes) = make()
        let plan = Fixture.plan(first: "2026-09-05")
        try plans.save(plan)
        try incomes.save(Fixture.record(.income, 90_000, on: "2026-11-07", plan: plan, planDay: "2026-11-06", planAmount: 90_000))
        var edited = try #require(plans.plan(id: plan.id))
        edited.name = "Оклад"
        try service.save(edited)
        
        #expect(incomes.spends(ofPlan: plan.id).map(\.planDay) == ["2026-11-06"])
        #expect(plans.plans.map(\.name) == ["Оклад"])
    }
    
    @Test func skipAndPauseAreStored() throws {
        let (service, plans, _) = make()
        let plan = Fixture.plan(first: "2026-09-05")
        try plans.save(plan)
        try service.skip(ExpectedIncome(plan: plan, date: Fixture.day("2026-11-05")))
        try service.togglePause(of: plan, today: Fixture.day("2026-11-10"))
        
        let stored = try #require(IncomePlanStore(stack: stack, incomes: SpendStore(stack: stack, kind: .income)).plan(id: plan.id))
        
        #expect(stored.skippedDays == ["2026-11-05"])
        #expect(stored.isArchived)
        #expect(stored.pauses == [PausePeriod(start: Fixture.day("2026-11-10"))])
    }
    
    @Test func movingTheIncomeDayMovesItsReceiptsAndNothingIsExpectedTwice() throws {
        let (service, plans, incomes) = make()
        var salary = Fixture.plan(first: "2026-09-05")
        try plans.save(salary)
        
        for day in ["2026-09-05", "2026-10-05", "2026-11-05"] {
            try incomes.save(Fixture.record(.income, 90_000, on: day, plan: salary, planDay: day, planAmount: 90_000))
        }
        
        salary.firstDate = Fixture.day("2026-09-07")
        try service.save(salary)
        
        #expect(Set(incomes.spends(ofPlan: salary.id).compactMap(\.planDay)) == ["2026-09-07", "2026-10-07", "2026-11-07"])
        #expect(schedule.expected(of: plans.plans, received: incomes.planned(), today: Fixture.day("2026-11-28")).isEmpty)
        
        salary.cycle = .biweekly
        try service.save(salary)
        let days = incomes.spends(ofPlan: salary.id).compactMap(\.planDay)
        let open = schedule.expected(of: plans.plans, received: incomes.planned(), today: Fixture.day("2026-11-28")).map(\.day)
        
        #expect(days.count == 3)
        #expect(Set(days).count == 3)
        #expect(Set(open).isDisjoint(with: days))
    }
}

@MainActor
struct CategoryRecordsTests {
    @Test func deletedCategoryLeavesBothJournalsAndPlans() throws {
        let stack = memoryStack()
        let categories = CategoryStore(stack: stack)
        let cafe = try categories.add(name: "Кафе", kind: .spending)
        let work = try categories.add(name: "Работа", kind: .income)
        let spending = SpendStore(stack: stack)
        let incomes = SpendStore(stack: stack, kind: .income)
        let plans = IncomePlanStore(stack: stack, incomes: incomes)
        var plan = Fixture.plan()
        plan.categoryID = work
        try spending.save(Fixture.record(.spending, on: "2026-11-05", categoryID: cafe))
        try incomes.save(Fixture.record(.income, on: "2026-11-05", categoryID: work))
        try plans.save(plan)
        
        #expect(spending.allSpends().first?.categoryID == cafe)
        #expect(incomes.allSpends().first?.categoryID == work)
        
        try categories.delete(try #require(categories.category(id: cafe)))
        try categories.delete(try #require(categories.category(id: work)))
        CategoryRecords(journals: [spending, incomes], plans: plans).refresh()
        
        #expect(spending.allSpends().first?.categoryID == nil)
        #expect(incomes.allSpends().first?.categoryID == nil)
        #expect(plans.plans.first?.categoryID == nil)
    }
}

@MainActor
struct MonthTotalsBalanceTests {
    @Test func earlyReceiptClosesItsPlannedDayInTheMonthBalance() throws {
        let stack = memoryStack()
        let spending = SpendStore(stack: stack)
        let incomes = SpendStore(stack: stack, kind: .income)
        let plans = IncomePlanStore(stack: stack, incomes: incomes)
        let currency = CurrencyManager(
            defaults: UserDefaults(suiteName: UUID().uuidString)!,
            cacheURL: FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        )
        currency.baseCode = "RUB"
        let salary = Fixture.plan(first: "2026-09-05")
        try plans.save(salary)
        try plans.save(Fixture.plan("Аванс", amount: 40_000, first: "2026-09-20"))
        try incomes.save(Fixture.record(.income, 90_000, on: "2026-10-31", plan: salary, planDay: "2026-11-05", planAmount: 90_000))
        try incomes.save(Fixture.record(.income, 12_400, on: "2026-11-27"))
        try spending.save(Fixture.record(.spending, 400, on: "2026-11-03"))
        
        let today = Fixture.day("2026-11-27")
        let totals = MonthTotals(
            paymentStore: PaymentStore(stack: stack),
            spendStore: spending,
            currency: currency
        )
        let schedule = IncomeScheduleCalculator(calendar: Fixture.calendar)
        let expected = schedule.expected(of: plans.plans, received: incomes.planned(), today: today)
        
        #expect(totals.summary(of: incomes.spends(inMonthOf: today)).amount == 12_400)
        #expect(schedule.summary(of: expected, baseCode: "RUB", convert: Fixture.sameCurrency) == CostSummary(amount: 40_000))
        #expect(totals.outgoing(inMonthOf: today, today: today).amount == 400)
        #expect(totals.summary(of: incomes.spends(inMonthOf: Fixture.day("2026-10-15"))).amount == 90_000)
    }
}

@MainActor
struct QAFlowsJournalSignalTests {
    private let stack = memoryStack()
    
    private func service(_ plans: IncomePlanStore, _ incomes: SpendStore) -> IncomePlanService {
        IncomePlanService(plans: plans, incomes: incomes, calendar: Fixture.calendar) {
            SpendCalculator().snapshot(of: $0, baseCode: "RUB", convert: Fixture.sameCurrency)
        }
    }
    
    @Test(arguments: JournalKind.allCases)
    func secondSaveOnTheSameDayStillSignalsTheJournal(kind: JournalKind) throws {
        let store = SpendStore(stack: stack, kind: kind)
        try store.save(Fixture.record(kind, 100, on: "2026-11-27"))
        let first = store.saveCount
        try store.save(Fixture.record(kind, 200, on: "2026-11-27"))
        
        #expect(store.spends(inMonthOf: Fixture.day("2026-11-01")).count == 2)
        #expect(store.saveCount != first)
    }
    
    @Test func editingTheScheduleDoesNotSendTheJournalToAnOldMonth() throws {
        let incomes = SpendStore(stack: stack, kind: .income)
        let plans = IncomePlanStore(stack: stack, incomes: incomes)
        let plan = Fixture.plan(first: "2026-01-05")
        try plans.save(plan)
        for day in ["2026-01-05", "2026-06-05", "2026-11-05"] {
            try incomes.save(Fixture.record(.income, 90_000, on: day, plan: plan, planDay: day, planAmount: 90_000))
        }
        let shown = incomes.lastSaved?.day
        let saves = incomes.saveCount
        var edited = try #require(plans.plan(id: plan.id))
        edited.firstDate = Fixture.day("2026-01-10")
        try service(plans, incomes).save(edited)
        
        #expect(Set(incomes.spends(ofPlan: plan.id).compactMap(\.planDay)) == ["2026-01-10", "2026-06-10", "2026-11-10"])
        #expect(incomes.lastSaved?.day == shown)
        #expect(incomes.saveCount == saves)
    }
    
    @Test func receivingShowsTheReceiptMonth() throws {
        let incomes = SpendStore(stack: stack, kind: .income)
        let plans = IncomePlanStore(stack: stack, incomes: incomes)
        let today = Fixture.day("2026-11-27")
        let plan = Fixture.plan(first: "2026-11-05")
        try plans.save(plan)
        try incomes.save(Fixture.record(.income, 90_000, on: "2026-10-05", plan: plan, planDay: "2026-10-05"))
        
        #expect(incomes.lastSaved?.day == Fixture.day("2026-10-05"))
        #expect(incomes.lastAdded?.planDay == "2026-10-05")
        
        let open = IncomeScheduleCalculator(calendar: Fixture.calendar).expected(of: plans.plans, received: incomes.planned(), today: today)
        #expect(open.map(\.day) == ["2026-11-05"])
        guard case .ready(let receipt) = service(plans, incomes).outcome(for: try #require(open.first), today: today) else {
            Issue.record("A known amount must not open the form")
            return
        }
        try service(plans, incomes).record(receipt)
        
        #expect(incomes.lastSaved?.day == today)
        #expect(incomes.spends(ofPlan: plan.id).map(\.planDay) == ["2026-11-05", "2026-10-05"])
    }
}

@MainActor
struct QAFlowsIsolationTests {
    private let stack = memoryStack()
    
    @Test func assetLedgerNeverReachesJournalsBalanceOrCurve() throws {
        let assets = AssetStore(stack: stack)
        let entries = AssetEntryStore(stack: stack, assetStore: assets)
        let flat = Asset(name: "Квартира", amount: 1_000_000, currencyCode: "RUB", category: .realEstate)
        try assets.save(flat)
        try entries.save(Fixture.entry(.income, 40_000, on: "2026-11-05", category: .rent, assetID: flat.id))
        try entries.save(Fixture.entry(.expense, 3_000, on: "2026-11-06", assetID: flat.id))
        
        let spending = SpendStore(stack: stack)
        let incomes = SpendStore(stack: stack, kind: .income)
        try spending.save(Fixture.record(.spending, 500, on: "2026-11-07"))
        try incomes.save(Fixture.record(.income, 1_000, on: "2026-11-08"))
        let currency = CurrencyManager(
            defaults: UserDefaults(suiteName: UUID().uuidString)!,
            cacheURL: FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        )
        currency.baseCode = "RUB"
        let today = Fixture.day("2026-11-27")
        let totals = MonthTotals(
            paymentStore: PaymentStore(stack: stack),
            spendStore: spending,
            currency: currency
        )
        let months = CashflowCalculator(calendar: Fixture.calendar).months(
            payments: [],
            spends: spending.allSpends(),
            incomes: incomes.allSpends(),
            categories: [],
            today: today,
            baseCode: "RUB",
            convert: Fixture.sameCurrency
        )
        
        #expect(entries.hasEntries)
        #expect(spending.allSpends().map(\.amount) == [500])
        #expect(incomes.allSpends().map(\.amount) == [1_000])
        #expect(totals.summary(of: incomes.spends(inMonthOf: today)).amount == 1_000)
        #expect(totals.outgoing(inMonthOf: today, today: today).amount == 500)
        #expect(months.map(\.income.amount) == [1_000])
        #expect(months.map(\.outgoing.amount) == [500])
    }
    
    @Test func editingAnIncomeNeverTurnsItIntoASpending() throws {
        let spending = SpendStore(stack: stack)
        let incomes = SpendStore(stack: stack, kind: .income)
        var income = Fixture.record(.income, 1_000, on: "2026-11-08")
        try incomes.save(income)
        income.amount = 1_200
        income.kind = .spending
        try incomes.save(income)
        
        #expect(incomes.allSpends().map(\.amount) == [1_200])
        #expect(incomes.allSpends().map(\.kind) == [.income])
        #expect(spending.allSpends().isEmpty)
    }
}

struct QAFlowsSnapshotTests {
    private let calculator = SpendCalculator()
    private let toRub: SpendCalculator.Conversion = { Fixture.exchange($0, $1, "RUB") }
    
    @Test func snapshotTakenOfflineIsFilledByTheLiveRateLater() {
        let offline = calculator.snapshot(of: Fixture.record(.spending, 10, code: "USD"), baseCode: "RUB") { _, _ in nil }
        
        #expect(offline.baseCode == "RUB")
        #expect(offline.baseAmount == nil)
        #expect(calculator.baseAmount(of: offline, baseCode: "RUB") { _, _ in nil } == nil)
        #expect(calculator.baseAmount(of: offline, baseCode: "RUB", convert: toRub) == 900)
    }
    
    @Test func switchingTheBaseCurrencyAndBackKeepsTheSavedSnapshot() {
        let saved = calculator.snapshot(of: Fixture.record(.spending, 10, code: "USD"), baseCode: "RUB", convert: toRub)
        let laterRate: SpendCalculator.Conversion = { amount, code in code == "USD" ? amount * 100 : nil }
        let euro = Decimal(9)
        
        #expect(saved.baseAmount == 900)
        #expect(calculator.baseAmount(of: saved, baseCode: "RUB", convert: laterRate) == 900)
        #expect(calculator.baseAmount(of: saved, baseCode: "EUR") { Fixture.exchange($0, $1, "EUR") } == euro)
        #expect(calculator.baseAmount(of: saved, baseCode: "USD") { _, _ in nil } == 10)
        #expect(calculator.baseAmount(of: saved, baseCode: "EUR") { _, _ in nil } == nil)
        #expect(calculator.summary(of: [saved, Fixture.record(.spending, 5, code: "EUR")], baseCode: "GBP") { _, _ in nil } == CostSummary(excludedCount: 2))
    }
}

@MainActor
struct IncomePlanStoreQATests {
    @Test func plansAreReadAgainAfterATimeZoneChange() throws {
        let stack = memoryStack()
        let store = IncomePlanStore(stack: stack, incomes: SpendStore(stack: stack, kind: .income))
        let plan = Fixture.plan(first: "2026-09-05")
        try store.save(plan)
        let entity = try #require(try stack.first(IncomePlanEntity.self, id: plan.id))
        entity.firstDay = "2026-09-06"
        try stack.save()
        
        NotificationCenter.default.post(name: .NSSystemTimeZoneDidChange, object: nil)
        
        #expect(store.plan(id: plan.id)?.firstDate == Fixture.day("2026-09-06"))
    }
}
