//
//  GoalTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import CoreData
import Foundation
import Testing

@MainActor
private func goal(
    _ name: String = "Отпуск",
    target: Decimal? = 150_000,
    code: String = "RUB",
    deadline: String? = nil,
    minutesAgo: Double = 0
) -> Goal {
    Goal(
        name: name,
        currencyCode: code,
        target: target,
        deadline: deadline.map(Fixture.day),
        createdAt: Date(timeIntervalSinceNow: -minutesAgo * 60)
    )
}

@MainActor
private func move(
    _ kind: GoalMoveKind = .deposit,
    _ amount: Decimal,
    code: String = "RUB",
    on day: String = "2026-11-20",
    goalID: UUID = UUID(),
    snapshot: (amount: Decimal, code: String)? = nil
) -> GoalMove {
    GoalMove(
        goalID: goalID,
        kind: kind,
        amount: amount,
        currencyCode: code,
        goalAmount: snapshot?.amount,
        goalCode: snapshot?.code,
        day: Fixture.day(day)
    )
}

@MainActor
struct GoalCalculatorTests {
    private let calculator = GoalCalculator()
    
    @Test func balanceIsDepositsMinusWithdrawals() {
        let moves = [move(.deposit, 50_000), move(.deposit, 20_000), move(.withdrawal, 5_000)]
        let balance = calculator.balance(of: moves, code: "RUB", exchange: Fixture.exchange)
        
        #expect(balance.deposited == 70_000)
        #expect(balance.withdrawn == 5_000)
        #expect(balance.saved == 65_000)
    }
    
    @Test func snapshotWinsOverLiveRateAndMissingRateIsExcluded() {
        let moves = [
            move(.deposit, 9_000, code: "RUB", snapshot: (100, "USD")),
            move(.deposit, 200, code: "USD"),
            move(.deposit, 10, code: "GEL")
        ]
        let balance = calculator.balance(of: moves, code: "USD", exchange: Fixture.exchange)
        
        #expect(balance.saved == 300)
        #expect(balance.excludedCount == 1)
    }
    
    @Test func progressIsClampedAndReachedNeedsTarget() {
        let trip = goal(target: 100)
        
        #expect(calculator.progress(of: trip, saved: 50) == 0.5)
        #expect(calculator.progress(of: trip, saved: 250) == 1)
        #expect(calculator.isReached(trip, saved: 100))
        #expect(!calculator.isReached(goal(target: nil), saved: 1_000_000))
        #expect(calculator.progress(of: goal(target: nil), saved: 10) == nil)
    }
    
    @Test func monthlyNeedSpreadsTheRestOverMonthsLeft() throws {
        let today = Fixture.day("2026-11-28")
        let trip = goal(target: 120_000, deadline: "2027-05-01")
        
        #expect(calculator.monthlyNeed(of: trip, saved: 60_000, today: today) == 10_000)
        #expect(calculator.monthlyNeed(of: goal(target: 120_000, deadline: "2026-11-30"), saved: 60_000, today: today) == 60_000)
        #expect(calculator.monthlyNeed(of: trip, saved: 120_000, today: today) == nil)
        #expect(calculator.monthlyNeed(of: goal(target: nil, deadline: "2027-05-01"), saved: 0, today: today) == nil)
    }
    
    @Test func pastDeadlineIsOverdueUntilReached() {
        let today = Fixture.day("2026-11-28")
        let late = goal(target: 100, deadline: "2026-11-01")
        
        #expect(calculator.isOverdue(late, saved: 50, today: today))
        #expect(!calculator.isOverdue(late, saved: 100, today: today))
        #expect(calculator.monthlyNeed(of: late, saved: 50, today: today) == nil)
    }
    
    @Test func ruleIsCappedByTheIncomeInGoalOrder() {
        let trip = goal("Отпуск")
        let net = goal("Подушка")
        let shares = calculator.rule([trip.id: 20_000, net.id: 15_000], for: 30_000, goals: [trip, net])
        
        #expect(shares == [GoalShare(goalID: trip.id, amount: 20_000), GoalShare(goalID: net.id, amount: 10_000)])
        #expect(calculator.rule([trip.id: 20_000], for: 30_000, goals: [net]).isEmpty)
    }
    
    @Test func suggestionTakesTheFreeAmountUpToWhatIsLeft() {
        #expect(calculator.suggestion(free: 100_000, remaining: 30_000) == 30_000)
        #expect(calculator.suggestion(free: 100_000, remaining: nil) == 100_000)
        #expect(calculator.suggestion(free: -5, remaining: 30_000) == 0)
    }
    
    @Test func setAsideUsesTheIncomeBaseSnapshot() {
        var salary = Fixture.record(.income, 100, code: "USD")
        salary.baseAmount = 9_000
        salary.baseCode = "RUB"
        let part = GoalMove(goalID: UUID(), incomeID: salary.id, amount: 30, currencyCode: "USD")
        let manual = move(.deposit, 500, code: "RUB")
        
        let months = calculator.setAside([part, manual], incomes: [salary.id: salary], baseCode: "RUB") { _, _ in nil }
        
        #expect(months == [Fixture.day("2026-11-01"): 2_700])
    }
    
    @Test func reachedDayIsWhenTheBalanceCrossedTheTarget() {
        let trip = goal(target: 100)
        let moves = [
            move(.deposit, 60, on: "2026-10-01", goalID: trip.id),
            move(.deposit, 50, on: "2026-10-10", goalID: trip.id),
            move(.withdrawal, 30, on: "2026-10-20", goalID: trip.id),
            move(.deposit, 40, on: "2026-11-02", goalID: trip.id)
        ]
        
        #expect(calculator.reachedDay(of: trip, moves: moves, exchange: Fixture.exchange) == Fixture.day("2026-11-02"))
    }
    
    @Test func reachedGoalsComeFirstThenByDeadline() {
        let later = goal("Позже", deadline: "2027-08-01", minutesAgo: 3)
        let sooner = goal("Раньше", deadline: "2027-02-01", minutesAgo: 2)
        let open = goal("Без срока", minutesAgo: 1)
        let done = goal("Готово", target: 10)
        
        let sorted = calculator.sorted([open, later, done, sooner], saved: [done.id: 10])
        
        #expect(sorted.map(\.name) == ["Готово", "Раньше", "Позже", "Без срока"])
    }
}

@MainActor
struct GoalSplitDraftTests {
    @Test func toggleAddsAndRemovesAndSharesSkipEmptyRows() {
        let trip = UUID()
        let net = UUID()
        var draft = GoalSplitDraft()
        
        draft.toggle(trip)
        draft.setText("30000", of: trip)
        draft.toggle(net)
        
        #expect(draft.shares == [GoalShare(goalID: trip, amount: 30_000)])
        #expect(draft.hasChanges)
        
        draft.toggle(trip)
        
        #expect(draft.shares.isEmpty)
        #expect(!draft.hasChanges)
        #expect(draft.isSelected(net))
    }
    
    @Test func tappedGoalFollowsTheIncomeAmount() {
        let trip = UUID()
        var draft = GoalSplitDraft()
        draft.toggle(trip)
        
        draft.rebalance(total: 100_000, reserved: 0, code: "RUB") { _, free in free }
        #expect(draft.shares == [GoalShare(goalID: trip, amount: 100_000)])
        
        draft.rebalance(total: 90_000, reserved: 10_000, code: "RUB") { _, free in free }
        #expect(draft.shares == [GoalShare(goalID: trip, amount: 80_000)])
    }
    
    @Test func typedSecondGoalTakesFromTheTappedOne() {
        let trip = UUID()
        let net = UUID()
        var draft = GoalSplitDraft()
        draft.toggle(trip)
        draft.rebalance(total: 100_000, reserved: 0, code: "RUB") { _, free in free }
        draft.toggle(net)
        draft.rebalance(total: 100_000, reserved: 0, code: "RUB") { _, free in free }
        
        draft.setText("30000", of: net)
        draft.rebalance(total: 100_000, reserved: 0, code: "RUB") { _, free in free }
        
        #expect(Set(draft.shares) == [GoalShare(goalID: trip, amount: 70_000), GoalShare(goalID: net, amount: 30_000)])
    }
    
    @Test func typedAmountIsNotOverwritten() {
        let trip = UUID()
        var draft = GoalSplitDraft()
        draft.toggle(trip)
        draft.setText("5000", of: trip)
        
        draft.rebalance(total: 100_000, reserved: 0, code: "RUB") { _, free in free }
        
        #expect(draft.shares == [GoalShare(goalID: trip, amount: 5_000)])
    }
    
    @Test func prefilledDraftHasNoChanges() {
        let trip = UUID()
        let draft = GoalSplitDraft([GoalShare(goalID: trip, amount: 20_000)])
        
        #expect(!draft.hasChanges)
        #expect(draft.allocated == 20_000)
        #expect(draft.rule == [trip: 20_000])
    }
}

@MainActor
struct GoalStoreTests {
    private let stack = CoreDataStack(storeURL: URL(fileURLWithPath: "/dev/null"))
    private let purchases = Fixture.purchases()
    
    private func stores() -> (incomes: SpendStore, goals: GoalStore, moves: GoalMoveStore, service: GoalService) {
        let incomes = SpendStore(stack: stack, kind: .income)
        let goals = GoalStore(stack: stack, purchases: purchases)
        let moves = GoalMoveStore(stack: stack, goalStore: goals, incomes: incomes)
        return (incomes, goals, moves, GoalService(incomes: incomes, goals: goals, moves: moves, exchange: Fixture.exchange))
    }
    
    @Test func goalSurvivesAReloadWithAllFields() throws {
        let (_, goals, _, _) = stores()
        var trip = goal(deadline: "2027-05-01")
        trip.icon = .trip
        trip.note = "Грузия"
        try goals.save(trip)
        
        let loaded = try #require(GoalStore(stack: stack, purchases: Fixture.purchases()).goal(id: trip.id))
        
        #expect(loaded.name == trip.name)
        #expect(loaded.icon == .trip)
        #expect(loaded.target == 150_000)
        #expect(loaded.deadline == Fixture.day("2027-05-01"))
        #expect(loaded.note == "Грузия")
    }
    
    @Test func initialAmountIsSavedAsADeposit() throws {
        let (_, goals, moves, _) = stores()
        let trip = goal()
        #expect(moves.allMoves.isEmpty)
        
        try goals.save(trip, initial: move(.deposit, 40_000, goalID: trip.id))
        
        #expect(moves.moves(of: trip.id).map(\.amount) == [40_000])
    }
    
    @Test func withdrawalLeftAfterADeletedDepositShowsAsMinus() throws {
        let (_, goals, moves, _) = stores()
        let trip = goal()
        let deposit = move(.deposit, 50_000, goalID: trip.id)
        try goals.save(trip, initial: deposit)
        try moves.save(move(.withdrawal, 40_000, goalID: trip.id))
        
        try moves.delete(deposit)
        try moves.save(move(.deposit, 15_000, goalID: trip.id))
        
        let balance = GoalCalculator().balance(of: moves.moves(of: trip.id), code: "RUB", exchange: Fixture.exchange)
        #expect(balance.saved == -25_000)
    }
    
    @Test func freeTierKeepsTheOldestActiveGoalOpen() throws {
        let (_, goals, _, _) = stores()
        let first = goal("Первая", minutesAgo: 5)
        let second = goal("Вторая", minutesAgo: 1)
        var done = goal("Готовая", minutesAgo: 9)
        done.completedAt = .now
        try goals.save(first)
        try goals.save(second)
        try goals.save(done)
        
        #expect(goals.activeGoals.map(\.id) == [first.id])
        #expect(goals.lockedGoals.map(\.id) == [second.id])
        #expect(goals.completedGoals.map(\.id) == [done.id])
        #expect(!goals.canAdd)
        
        purchases.testTier = .premium
        
        #expect(goals.canAdd)
    }
    
    @Test func incomeWithPartsIsSavedTogether() throws {
        let (incomes, goals, moves, service) = stores()
        let trip = goal()
        try goals.save(trip)
        let salary = Fixture.record(.income, 100_000)
        
        try service.save(income: salary, shares: [GoalShare(goalID: trip.id, amount: 30_000)])
        
        #expect(incomes.allSpends().map(\.amount) == [100_000])
        #expect(moves.parts(ofIncome: salary.id).map(\.amount) == [30_000])
        #expect(moves.moves(of: trip.id).first?.goalAmount == 30_000)
    }
    
    @Test func partsFollowTheIncomeDateAndCurrency() throws {
        let (_, goals, moves, service) = stores()
        let trip = goal(code: "USD")
        try goals.save(trip)
        var salary = Fixture.record(.income, 90_000, on: "2026-11-05")
        try service.save(income: salary, shares: [GoalShare(goalID: trip.id, amount: 9_000)])
        
        salary.day = Fixture.day("2026-11-07")
        try service.save(income: salary, shares: [GoalShare(goalID: trip.id, amount: 9_000)])
        
        let part = try #require(moves.parts(ofIncome: salary.id).first)
        #expect(part.day == Fixture.day("2026-11-07"))
        #expect(part.goalAmount == 100)
        #expect(part.goalCode == "USD")
    }
    
    @Test func removingAGoalFromTheSplitDeletesOnlyItsPart() throws {
        let (_, goals, moves, service) = stores()
        let trip = goal("Отпуск", minutesAgo: 2)
        let net = goal("Подушка", minutesAgo: 1)
        try goals.save(trip)
        try goals.save(net)
        let salary = Fixture.record(.income, 100_000)
        
        try service.save(income: salary, shares: [GoalShare(goalID: trip.id, amount: 20_000)])
        try service.save(income: salary, shares: [])
        
        #expect(moves.parts(ofIncome: salary.id).isEmpty)
        #expect(try stack.count(of: SpendEntity.self) == 1)
    }
    
    @Test func lockedGoalPartsStayWhenTheIncomeIsEdited() throws {
        let (_, goals, moves, service) = stores()
        let open = goal("Открытая", minutesAgo: 5)
        let locked = goal("Закрытая", minutesAgo: 1)
        try goals.save(open)
        try goals.save(locked)
        let salary = Fixture.record(.income, 100_000)
        let entity = try #require(try stack.first(GoalEntity.self, id: locked.id))
        try SpendStore(stack: stack, kind: .income).save(salary) { income, spend in
            let part = GoalMoveEntity(context: stack.context)
            part.update(from: GoalMove(goalID: locked.id, amount: 10_000, currencyCode: "RUB", day: spend.day), goal: entity)
            part.income = income
        }
        moves.refresh()
        
        try service.save(income: salary, shares: [GoalShare(goalID: open.id, amount: 5_000)])
        
        #expect(Set(moves.parts(ofIncome: salary.id).map(\.amount)) == [5_000, 10_000])
        #expect(service.lockedAmount(ofIncome: salary.id) == 10_000)
    }
    
    @Test func deletingAnIncomeDeletesItsPartsOnly() throws {
        let (incomes, goals, moves, service) = stores()
        let trip = goal()
        try goals.save(trip, initial: move(.deposit, 50_000, goalID: trip.id))
        let salary = Fixture.record(.income, 100_000)
        try service.save(income: salary, shares: [GoalShare(goalID: trip.id, amount: 20_000)])
        
        try incomes.delete(salary)
        
        #expect(moves.moves(of: trip.id).map(\.amount) == [50_000])
        #expect(goals.goal(id: trip.id) != nil)
    }
    
    @Test func deletingAPartKeepsTheIncome() throws {
        let (incomes, goals, moves, service) = stores()
        let trip = goal()
        try goals.save(trip)
        let salary = Fixture.record(.income, 100_000)
        try service.save(income: salary, shares: [GoalShare(goalID: trip.id, amount: 20_000)])
        
        try moves.delete(try #require(moves.parts(ofIncome: salary.id).first))
        
        #expect(incomes.allSpends().map(\.id) == [salary.id])
        #expect(moves.parts(ofIncome: salary.id).isEmpty)
    }
    
    @Test func deletingAGoalDeletesItsMovesButNotIncomes() throws {
        let (incomes, goals, moves, service) = stores()
        let trip = goal()
        try goals.save(trip)
        let salary = Fixture.record(.income, 100_000)
        try service.save(income: salary, shares: [GoalShare(goalID: trip.id, amount: 20_000)])
        
        try goals.delete(trip)
        moves.refresh()
        
        #expect(try stack.count(of: GoalMoveEntity.self) == 0)
        #expect(incomes.allSpends().count == 1)
    }
    
    @Test func movesNeverLeakIntoIncomeQueries() throws {
        let (incomes, goals, _, service) = stores()
        let trip = goal()
        try goals.save(trip, initial: move(.deposit, 50_000, goalID: trip.id))
        let salary = Fixture.record(.income, 100_000)
        try service.save(income: salary, shares: [GoalShare(goalID: trip.id, amount: 20_000)])
        
        #expect(incomes.allSpends().map(\.amount) == [100_000])
        #expect(incomes.months == [Fixture.day("2026-11-01")])
        #expect(SpendStore(stack: stack).allSpends().isEmpty)
    }
    
    @Test func ruleIsAppliedWhenAReceiptIsRecorded() throws {
        let (_, goals, moves, service) = stores()
        let trip = goal()
        try goals.save(trip)
        let receipt = Fixture.record(.income, 25_000)
        
        try service.record(receipt, rule: [trip.id: 30_000])
        
        #expect(moves.parts(ofIncome: receipt.id).map(\.amount) == [25_000])
    }
    
    @Test func ruleStopsAtWhatIsLeftToTheTarget() throws {
        let (_, goals, moves, service) = stores()
        let trip = goal(target: 100_000)
        try goals.save(trip, initial: move(.deposit, 95_000, goalID: trip.id))
        let receipt = Fixture.record(.income, 50_000)
        
        try service.record(receipt, rule: [trip.id: 20_000])
        
        #expect(moves.parts(ofIncome: receipt.id).map(\.amount) == [5_000])
    }
    
    @Test func reachedGoalsAreSkippedByTheRule() throws {
        let (_, goals, moves, service) = stores()
        let trip = goal(target: 10_000)
        try goals.save(trip, initial: move(.deposit, 10_000, goalID: trip.id))
        let receipt = Fixture.record(.income, 25_000)
        
        try service.record(receipt, rule: [trip.id: 5_000])
        
        #expect(moves.parts(ofIncome: receipt.id).isEmpty)
    }
    
    @Test func everythingSurvivesARealFileAndANewStack() throws {
        let url = try TestPlace.storeURL()
        let trip = goal()
        let salary = Fixture.record(.income, 100_000)
        
        do {
            let stack = CoreDataStack(storeURL: url)
            let incomes = SpendStore(stack: stack, kind: .income)
            let goals = GoalStore(stack: stack, purchases: Fixture.purchases())
            let moves = GoalMoveStore(stack: stack, goalStore: goals, incomes: incomes)
            try goals.save(trip)
            try GoalService(incomes: incomes, goals: goals, moves: moves, exchange: Fixture.exchange)
                .save(income: salary, shares: [GoalShare(goalID: trip.id, amount: 30_000)])
        }
        
        let stack = CoreDataStack(storeURL: url)
        let incomes = SpendStore(stack: stack, kind: .income)
        let goals = GoalStore(stack: stack, purchases: Fixture.purchases())
        let moves = GoalMoveStore(stack: stack, goalStore: goals, incomes: incomes)
        
        #expect(goals.goal(id: trip.id)?.name == trip.name)
        #expect(moves.parts(ofIncome: salary.id).map(\.amount) == [30_000])
        #expect(incomes.allSpends().map(\.amount) == [100_000])
    }
    
    @Test func completingAGoalChangesOnlyTheDateOfTheStoredGoal() throws {
        let usage = try Usage()
        let trip = Goal(name: "Отпуск", currencyCode: "RUB", target: 150_000)
        var renamed = trip
        renamed.name = "Грузия"
        try usage.goals.save(renamed)
        
        try usage.goals.setCompleted(trip, at: Usage.today)
        
        #expect(usage.goals.goal(id: trip.id)?.completedAt == Usage.today)
        #expect(usage.goals.completedGoals.map(\.name) == ["Грузия"])
        
        try usage.goals.setCompleted(trip, at: nil)
        
        #expect(usage.goals.completedGoals.isEmpty)
        #expect(usage.goals.activeGoals.map(\.id) == [trip.id])
    }
}

@MainActor
struct GoalChartTests {
    @Test func setAsideIsDrawnOnTopOfTheIncomeBar() {
        var month = FlowMonth(start: Fixture.day("2026-11-01"))
        month.income = CostSummary(amount: 100_000)
        month.setAside = 30_000
        
        let chart = CashflowChartFactory(formatter: CashflowFormatter(locale: Locale(identifier: "ru_RU")))
            .chart(of: [month], lockedCount: 0, focus: nil, selection: nil, spoken: { _ in "" }, lockedText: "", today: .now)
        let income = chart.bars.filter { $0.group == "income" }
        
        #expect(income.map(\.value) == [70_000, 30_000])
        #expect(income.map(\.isSetAside) == [false, true])
        #expect(chart.income == [100_000])
    }
    
    @Test func incomeBarStaysWholeWithoutGoals() {
        var month = FlowMonth(start: Fixture.day("2026-11-01"))
        month.income = CostSummary(amount: 100_000)
        
        let chart = CashflowChartFactory(formatter: CashflowFormatter(locale: Locale(identifier: "ru_RU")))
            .chart(of: [month], lockedCount: 0, focus: nil, selection: nil, spoken: { _ in "" }, lockedText: "", today: .now)
        
        #expect(chart.bars.filter { $0.group == "income" }.map(\.value) == [100_000])
    }
}

@MainActor
struct GoalExportTests {
    @Test func movesBecomeRowsOldestFirstWithSigns() async throws {
        let trip = goal()
        let moves = [
            move(.withdrawal, 5_000, on: "2026-11-25", goalID: trip.id, snapshot: (5_000, "RUB")),
            move(.deposit, 20_000, on: "2026-11-05", goalID: trip.id, snapshot: (20_000, "RUB"))
        ]
        
        let file = GoalExporter().file(for: moves, goals: [trip], today: Fixture.day("2026-11-28"), exchange: Fixture.exchange) { _ in nil }
        let lines = try await file.text().split(whereSeparator: \.isNewline)
        
        try #require(lines.count == 3)
        #expect(lines[1].contains("2026-11-05"))
        #expect(lines[2].contains("-5000"))
    }
}
