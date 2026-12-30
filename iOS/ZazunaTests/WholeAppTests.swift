//
//  WholeAppTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import CoreData
import Foundation
import Testing

@MainActor
struct WholeAppTests {
    @Test func aNewUserSeesSeededCategoriesAndEmptyScreens() throws {
        let usage = try Usage()
        
        for kind in CategoryKind.allCases {
            #expect(usage.categories.categories(of: kind).compactMap(\.preset) == DefaultCategory.presets(for: kind))
        }
        
        #expect(usage.payments.payments.isEmpty)
        #expect(!usage.spends.hasSpends)
        #expect(!usage.incomes.hasSpends)
        #expect(!usage.goals.hasGoals)
        #expect(usage.assets.assets.isEmpty)
        #expect(usage.history().isEmpty)
        
        let reopened = try Usage(url: usage.url)
        #expect(reopened.categories.categories.count == usage.categories.categories.count)
    }
    
    @Test func anOrdinaryRubleMonthAddsUpEverywhere() throws {
        let usage = try Usage()
        _ = try usage.payment("Netflix", 799, first: "2026-01-15", minutesAgo: 3)
        _ = try usage.payment("Спортзал", 12_000, kind: .expense, cycle: .yearly, first: "2026-03-10", minutesAgo: 2)
        _ = try usage.payment("Аренда", 45_000, kind: .expense, first: "2026-01-01", minutesAgo: 1)
        
        for (amount, day) in [(Decimal(1_200), "2026-11-03"), (3_450, "2026-11-15"), (800, "2026-11-27")] {
            _ = try usage.spend(amount, on: day)
        }
        
        let salary = Fixture.plan("Зарплата", amount: 150_000, first: "2026-09-05")
        try usage.plans.save(salary)
        try usage.incomes.save(Fixture.record(.income, 150_000, on: "2026-11-05", plan: salary, planDay: "2026-11-05", planAmount: 150_000))
        _ = try usage.spend(5_000, on: "2026-11-20", kind: .income)
        
        let monthly = TotalsCalculator(calendar: Fixture.calendar).summary(
            of: usage.payments.payments,
            mode: .timeAdjusted,
            period: .month,
            today: Usage.today,
            convert: Usage.toBase
        )
        let november = try #require(usage.month("2026-11-28"))
        let journal = SpendCalculator().summary(of: usage.spends.spends(inMonthOf: Usage.today), baseCode: Usage.baseCode, convert: Usage.toBase)
        
        #expect(usage.payments.payments.map(\.name).sorted() == ["Netflix", "Спортзал"])
        #expect(usage.payments.lockedPayments.map(\.name) == ["Аренда"])
        #expect(monthly.amount == Decimal(799 + 1000))
        #expect(journal.amount == 5_450)
        #expect(november.outgoing.amount == Decimal(799 + 5450))
        #expect(november.income.amount == 155_000)
        #expect(usage.history().count == 11)
        #expect(try #require(usage.month("2026-03-15")).outgoing.amount == Decimal(799 + 12000))
        #expect(try #require(usage.month("2026-04-15")).outgoing.amount == 799)
    }
    
    @Test func foreignCurrenciesConvertAndUnknownOnesAreCountedAsExcluded() throws {
        let usage = try Usage()
        _ = try usage.payment("Spotify", 10, code: "USD", first: "2026-01-02")
        let euro = try usage.spend(20, on: "2026-11-10", code: "EUR")
        _ = try usage.spend(100, on: "2026-11-11", code: "GEL")
        
        let monthly = TotalsCalculator(calendar: Fixture.calendar).summary(
            of: usage.payments.payments,
            mode: .timeAdjusted,
            period: .month,
            today: Usage.today,
            convert: Usage.toBase
        )
        let journal = SpendCalculator().summary(of: usage.spends.spends(inMonthOf: Usage.today), baseCode: Usage.baseCode, convert: Usage.toBase)
        let november = try #require(usage.month("2026-11-28"))
        
        #expect(monthly.amount == 900)
        #expect(monthly.excludedCount == 0)
        #expect(euro.baseAmount.map(Usage.rounded) == 2_000)
        #expect(euro.baseCode == "RUB")
        #expect(Usage.rounded(journal.amount) == 2_000)
        #expect(journal.excludedCount == 1)
        #expect(Usage.rounded(november.outgoing.amount) == Decimal(900 + 2000))
        #expect(november.outgoing.excludedCount == 1)
    }
    
    @Test func aRegularIncomeIsSkippedReceivedAndPaused() throws {
        let usage = try Usage()
        var salary = Fixture.plan("Зарплата", amount: 150_000, first: "2026-09-05")
        salary.skip(Fixture.day("2026-10-05"))
        try usage.plans.save(salary)
        try usage.incomes.save(Fixture.record(.income, 150_000, on: "2026-09-05", plan: salary, planDay: "2026-09-05", planAmount: 150_000))
        
        let schedule = IncomeScheduleCalculator(calendar: Fixture.calendar)
        let expected = schedule.expected(of: usage.plans.plans, received: usage.incomes.planned(), today: Usage.today)
        #expect(expected.map(\.date) == Fixture.days("2026-11-05"))
        
        let history = schedule.history(of: salary, received: usage.incomes.spends(ofPlan: salary.id), today: Usage.today)
        #expect(history.map(\.status) == [.expected, .expected, .skipped, .received])
        #expect(history.map(\.date) == Fixture.days("2026-12-05", "2026-11-05", "2026-10-05", "2026-09-05"))
        
        let november = try #require(expected.first)
        guard case .ready(let receipt) = usage.planService.outcome(for: november, today: Usage.today) else {
            Issue.record("Known amount must be received in one tap")
            return
        }
        
        try usage.planService.record(receipt)
        
        #expect(schedule.expected(of: usage.plans.plans, received: usage.incomes.planned(), today: Usage.today).isEmpty)
        #expect(try #require(usage.month("2026-11-28")).income.amount == 150_000)
        
        try usage.planService.togglePause(of: salary.id, today: Usage.today)
        let paused = try #require(usage.plans.plan(id: salary.id))
        let december = Fixture.day("2026-12-10")
        
        #expect(paused.isArchived)
        #expect(schedule.expected(of: usage.plans.plans, received: usage.incomes.planned(), today: december).isEmpty)
    }
    
    @Test func goalsTakePartsOfIncomesWithoutChangingIncomeTotals() throws {
        let usage = try Usage()
        let trip = Goal(name: "Отпуск", currencyCode: "RUB", target: 120_000, deadline: Fixture.day("2027-05-01"))
        try usage.goals.save(trip)
        
        let bonus = try usage.spend(100_000, on: "2026-11-02", kind: .income)
        try usage.goalService.save(income: bonus, shares: [GoalShare(goalID: trip.id, amount: 30_000)])
        
        var salary = Fixture.plan("Зарплата", amount: 25_000, first: "2026-11-05")
        salary.goalSplits = [trip.id: 20_000]
        try usage.plans.save(salary)
        let expectation = try #require(IncomeScheduleCalculator(calendar: Fixture.calendar)
            .expected(of: usage.plans.plans, received: usage.incomes.planned(), today: Usage.today).first)
        guard case .ready(let receipt) = usage.planService.outcome(for: expectation, today: Usage.today) else {
            Issue.record("Known amount must be received in one tap")
            return
        }
        try usage.planService.record(receipt)
        try usage.moves.save(GoalMove(goalID: trip.id, kind: .withdrawal, amount: 5_000, currencyCode: "RUB", goalAmount: 5_000, goalCode: "RUB"))
        
        let calculator = GoalCalculator(calendar: Fixture.calendar)
        let saved = calculator.balance(of: usage.moves.moves(of: trip.id), code: "RUB", exchange: Fixture.exchange).saved
        let setAside = calculator.setAside(
            usage.moves.allMoves,
            incomes: Dictionary(uniqueKeysWithValues: usage.incomes.allSpends().map { ($0.id, $0) }),
            baseCode: Usage.baseCode,
            convert: Usage.toBase
        )
        let november = try #require(usage.month("2026-11-28"))
        
        #expect(saved == 45_000)
        #expect(calculator.progress(of: trip, saved: saved) == 0.375)
        #expect(calculator.monthlyNeed(of: trip, saved: saved, today: Usage.today) == 12_500)
        #expect(setAside[november.start] == 50_000)
        #expect(november.income.amount == 125_000)
        
        for income in usage.incomes.allSpends() {
            let parts = usage.moves.parts(ofIncome: income.id).reduce(Decimal(0)) { $0 + $1.amount }
            #expect(parts <= income.amount)
        }
        
        try usage.incomes.delete(bonus)
        let left = calculator.balance(of: usage.moves.moves(of: trip.id), code: "RUB", exchange: Fixture.exchange).saved
        
        #expect(left == 15_000)
        #expect(try #require(usage.month("2026-11-28")).income.amount == 25_000)
    }
    
    @Test func withoutPremiumOnlyTheOldestItemsStayOpenAndCount() throws {
        let usage = try Usage()
        let names = ["Первая", "Вторая", "Третья", "Четвёртая"]
        
        for (index, name) in names.enumerated() {
            _ = try usage.payment(name, 100, first: "2026-11-01", minutesAgo: Double(10 - index))
        }
        
        var flat = Asset(name: "Квартира", amount: 10_000_000, currencyCode: "RUB", category: .realEstate)
        flat.createdAt = Date(timeIntervalSinceNow: -600)
        try usage.assets.save(flat)
        try usage.assets.save(Asset(name: "Машина", amount: 2_000_000, currencyCode: "RUB", category: .vehicles))
        
        let first = Goal(name: "Отпуск", currencyCode: "RUB", target: 100_000, createdAt: Date(timeIntervalSinceNow: -600))
        let second = Goal(name: "Ноутбук", currencyCode: "RUB", target: 200_000)
        try usage.goals.save(first, initial: GoalMove(goalID: first.id, amount: 10_000, currencyCode: "RUB", goalAmount: 10_000, goalCode: "RUB"))
        try usage.goals.save(second, initial: GoalMove(goalID: second.id, amount: 50_000, currencyCode: "RUB", goalAmount: 50_000, goalCode: "RUB"))
        
        let monthly = TotalsCalculator(calendar: Fixture.calendar).summary(
            of: usage.payments.payments,
            mode: .timeAdjusted,
            period: .month,
            today: Usage.today,
            convert: Usage.toBase
        )
        
        #expect(Set(usage.payments.payments.map(\.name)) == ["Первая", "Вторая"])
        #expect(Set(usage.payments.lockedPayments.map(\.name)) == ["Третья", "Четвёртая"])
        #expect(monthly.amount == 200)
        #expect(try #require(usage.month("2026-11-28")).outgoing.amount == 200)
        #expect(usage.assets.assets.map(\.name) == ["Квартира"])
        #expect(AssetCalculator().summary(of: usage.assets.assets, convert: Usage.toBase).amount == 10_000_000)
        #expect(usage.goals.activeGoals.map(\.id) == [first.id])
        #expect(usage.goals.lockedGoals.map(\.id) == [second.id])
        #expect(usage.moves.allMoves.map(\.amount) == [10_000])
        #expect(usage.moves.moves(of: second.id).isEmpty)
    }
    
    @Test func monthEndsLeapYearsAndEndDatesSetTheCharges() throws {
        let usage = try Usage()
        let recurrence = RecurrenceCalculator(calendar: Fixture.calendar)
        let monthEnd = try usage.payment("Хостинг", 300, first: "2026-01-31")
        let ending = try usage.payment("Курс", 5_000, first: "2026-01-10", last: "2026-06-30", minutesAgo: 1)
        let leap = Fixture.payment(name: "Домен", amount: 1_000, cycle: .yearly, first: "2028-02-29")
        
        #expect(recurrence.dueDates(for: monthEnd, from: Fixture.day("2026-02-01"), until: Fixture.day("2026-05-01"))
            == Fixture.days("2026-02-28", "2026-03-31", "2026-04-30"))
        #expect(recurrence.dueDates(for: monthEnd, from: Fixture.day("2028-02-01"), until: Fixture.day("2028-03-01"))
            == Fixture.days("2028-02-29"))
        #expect(recurrence.dueDates(for: leap, from: Fixture.day("2029-01-01"), until: Fixture.day("2030-01-01")).count == 1)
        #expect(recurrence.dueDates(for: ending, from: Fixture.day("2026-07-01"), until: Fixture.day("2027-01-01")).isEmpty)
        #expect(recurrence.dueDates(for: ending, from: Fixture.day("2026-01-01"), until: Fixture.day("2026-07-01")).count == 6)
        #expect(try #require(usage.month("2026-07-15")).outgoing.amount == 300)
        #expect(try #require(usage.month("2026-06-15")).outgoing.amount == Decimal(300 + 5000))
    }
    
    @Test func anAssetLedgerAddsUpAndGoesAwayWithItsAsset() throws {
        let usage = try Usage()
        let flat = Asset(name: "Квартира", amount: 10_000_000, currencyCode: "RUB", category: .realEstate)
        try usage.assets.save(flat)
        
        try usage.entries.save(Fixture.entry(.income, 60_000, on: "2026-11-01", category: .rent, assetID: flat.id))
        try usage.entries.save(Fixture.entry(.expense, 15_000, on: "2026-11-10", assetID: flat.id))
        var repair = Fixture.entry(.expense, 100, on: "2026-11-12", code: "USD", assetID: flat.id)
        repair.assetAmount = 9_000
        repair.assetCode = "RUB"
        try usage.entries.save(repair)
        try usage.entries.save(Fixture.entry(.expense, 1_000, on: "2026-10-20", assetID: flat.id))
        
        let calculator = AssetLedgerCalculator(calendar: Fixture.calendar)
        let november = calculator.entries(usage.entries.entries(of: flat.id), in: .month(Usage.today))
        let summary = calculator.summary(of: november, code: "RUB", exchange: Fixture.noExchange)
        
        #expect(november.count == 3)
        #expect(summary.income == 60_000)
        #expect(summary.expense == 24_000)
        #expect(summary.net == 36_000)
        #expect(summary.excludedCount == 0)
        #expect(usage.history().isEmpty)
        
        try usage.assets.delete(flat)
        usage.entries.refresh()
        
        #expect(usage.entries.storedCount(of: flat.id) == 0)
        #expect(try usage.stack.count(of: AssetEntryEntity.self) == 0)
    }
    
    @Test func exportsHaveEveryRecordAndSurviveTrickyNotes() async throws {
        let usage = try Usage()
        _ = try usage.payment("Netflix; \"премиум\"", 799, first: "2026-01-15")
        _ = try usage.payment("=SUM(A1)", 100, first: "2026-02-01")
        _ = try usage.spend(1_200, on: "2026-11-03", note: "Кофе, булка; \"сдача\"\nвторая строка")
        _ = try usage.spend(30, on: "2026-11-04", code: "USD", note: "-5 на чай")
        let income = try usage.spend(100_000, on: "2026-11-05", kind: .income)
        let trip = Goal(name: "Отпуск, Грузия", currencyCode: "RUB", target: 120_000)
        try usage.goals.save(trip)
        try usage.goalService.save(income: income, shares: [GoalShare(goalID: trip.id, amount: 30_000)])
        try usage.moves.save(GoalMove(goalID: trip.id, kind: .withdrawal, amount: 5_000, currencyCode: "RUB", goalAmount: 5_000, goalCode: "RUB"))
        let spends = usage.spends.allSpends()
        let incomes = usage.incomes.allSpends()
        
        let files = [
            PaymentExporter().file(for: usage.payments.payments, today: Usage.today) { _ in nil },
            SpendExporter().file(kind: .spending, today: Usage.today, baseCode: "RUB", baseAmount: { $0.baseAmount }, category: { _ in nil }, load: { spends }),
            SpendExporter().file(kind: .income, today: Usage.today, baseCode: "RUB", baseAmount: { $0.baseAmount }, category: { _ in nil }, load: { incomes }),
            GoalExporter().file(for: usage.moves.allMoves, goals: usage.goals.goals, today: Usage.today, exchange: Fixture.exchange) { _ in "Доход" }
        ]
        let expectedRows = [2, 2, 1, 2]
        
        for (file, count) in zip(files, expectedRows) {
            let rows = try await CSV.rows(file.text())
            let header = try #require(rows.first)
            
            #expect(rows.count == count + 1, "\(file.name)")
            #expect(rows.allSatisfy { $0.count == header.count }, "\(file.name)")
            #expect(file.name.hasSuffix("2026-11-28.csv"))
        }
        
        let paymentRows = try await CSV.rows(files[0].text()).joined().joined(separator: "|")
        let spendRows = try await CSV.rows(files[1].text()).joined().joined(separator: "|")
        
        #expect(paymentRows.contains("Netflix; \"премиум\""))
        #expect(paymentRows.contains("'=SUM(A1)"))
        #expect(spendRows.contains("Кофе, булка; \"сдача\"\nвторая строка"))
        #expect(spendRows.contains("'-5 на чай"))
    }
    
    @Test func everythingSurvivesARelaunch() throws {
        let url = try Usage.newURL()
        let trip = Goal(name: "Отпуск", currencyCode: "RUB", target: 120_000)
        let flat = Asset(name: "Квартира", amount: 10_000_000, currencyCode: "RUB", category: .realEstate)
        var salary = Fixture.plan("Зарплата", amount: 150_000, first: "2026-09-05")
        salary.goalSplits = [trip.id: 20_000]
        
        do {
            let usage = try Usage(url: url)
            _ = try usage.payment("Netflix", 799, first: "2026-01-15")
            _ = try usage.spend(1_200, on: "2026-11-03", note: "Кофе")
            try usage.plans.save(salary)
            try usage.goals.save(trip)
            let bonus = try usage.spend(50_000, on: "2026-11-02", kind: .income)
            try usage.goalService.save(income: bonus, shares: [GoalShare(goalID: trip.id, amount: 10_000)])
            try usage.assets.save(flat)
            try usage.entries.save(Fixture.entry(.income, 60_000, on: "2026-11-01", category: .rent, assetID: flat.id))
            _ = try usage.categories.add(name: "Хобби", kind: .spending)
        }
        
        let relaunched = try Usage(url: url)
        
        #expect(relaunched.stack.isReady)
        #expect(relaunched.payments.payments.map(\.name) == ["Netflix"])
        #expect(relaunched.spends.allSpends().map(\.note) == ["Кофе"])
        #expect(relaunched.plans.plan(id: salary.id)?.goalSplits == [trip.id: 20_000])
        #expect(relaunched.goals.goal(id: trip.id)?.target == 120_000)
        #expect(relaunched.moves.allMoves.map(\.amount) == [10_000])
        #expect(relaunched.entries.entries(of: flat.id).count == 1)
        #expect(relaunched.categories.categories(of: .spending).last?.title == "Хобби")
        #expect(relaunched.categories.categories(of: .spending).count == DefaultCategory.presets(for: .spending).count + 1)
        #expect(try #require(relaunched.month("2026-11-28")).income.amount == 50_000)
    }
}
