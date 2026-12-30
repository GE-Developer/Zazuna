//
//  GoalItemFactory.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct GoalItemFactory {
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    private var dates: IncomeDateFormatter {
        Formatters.current.incomeDates
    }
    
    private var percent: PercentFormatter {
        Formatters.current.percent
    }
    
    private var monthTitles: SpendDateFormatter {
        Formatters.current.dates
    }
    
    private let store = GoalMoveStore.shared
    private let goals = GoalStore.shared
    private let incomes = SpendStore.incomes
    private let spendFactory = SpendItemFactory()
    private let currency = CurrencyManager.shared
    private let calculator = GoalCalculator()
    private let pace = PaceFormatter()
    
    func item(for goal: Goal, today: Date) -> GoalItem {
        item(for: goal, moves: store.moves(of: goal.id), today: today)
    }
    
    func item(for goal: Goal, moves: [GoalMove], today: Date) -> GoalItem {
        let balance = calculator.balance(of: moves, code: goal.currencyCode, exchange: currency.exchange)
        return item(for: goal, balance: balance, today: today)
    }
    
    func item(for goal: Goal, balance: GoalBalance, today: Date) -> GoalItem {
        let saved = balance.saved
        let status = calculator.status(of: goal, saved: saved, today: today)
        let monthly = status == .saving ? calculator.monthlyNeed(of: goal, saved: saved, today: today) : nil
        let progress = calculator.progress(of: goal, saved: saved)
        let strings = money.approximateStrings(money.roundedStrings(saved, code: goal.currencyCode), if: balance.excludedCount > 0)
        let targetText = goal.target.map { String(format: L10n("Goals.of"), money.roundedStrings($0, code: goal.currencyCode).full) }
        let subtitle = subtitle(of: goal, status: status, monthly: monthly, today: today)
        let percentText = progress.map { percent.ratioString($0) }
        
        return GoalItem(
            color: goals.color(of: goal.id),
            goal: goal,
            saved: strings,
            savedAmount: saved,
            status: status,
            accessibilityLabel: [goal.name, [strings.full, targetText].compactMap(\.self).joined(separator: " "), percentText, subtitle]
                .compactMap(\.self)
                .joined(separator: ", "),
            targetText: targetText,
            subtitle: subtitle,
            progress: status == .completed ? nil : progress,
            monthlyNeed: monthly,
            isApproximate: balance.excludedCount > 0
        )
    }
    
    func moveItem(for move: GoalMove, goal: Goal, incomes: [UUID: Spend]) -> GoalMoveItem {
        let income = move.incomeID.flatMap { incomes[$0] }
        let spendItem = income.map { spendFactory.item(for: $0) }
        let note = move.note.singleLine
        let title = spendItem?.title ?? (note.isEmpty ? move.kind.title : note)
        let subtitle = income.map { String(format: L10n("Goals.fromIncome"), money.trimmedStrings($0.amount, code: $0.currencyCode).full) }
            ?? (note.isEmpty ? nil : move.kind.title)
        let amount = money.signedStrings(move.kind.sign * move.amount, code: move.currencyCode)
        let convertedText = convertedText(for: move, goal: goal)
        
        return GoalMoveItem(
            subtitle: subtitle,
            accessibilityLabel: [title, subtitle, amount.full, convertedText].compactMap(\.self).joined(separator: ", "),
            move: move,
            income: income,
            category: spendItem?.category,
            color: spendItem?.color ?? (move.kind == .deposit ? .income : .category(index: nil)),
            title: title,
            amount: amount,
            convertedText: convertedText
        )
    }
    
    func groups(of moves: [GoalMove], goal: Goal, today: Date) -> [TotalGroup<GoalMoveItem>] {
        let calendar = Calendar.zazuna
        let linked = self.incomes.spends(ids: moves.compactMap(\.incomeID))
        let incomes = Dictionary(linked.map { ($0.id, $0) }) { first, _ in first }
        let groups = Dictionary(grouping: moves) { calendar.monthStart(of: $0.day) }
        
        return groups.keys.sorted(by: >).map { start in
            let moves = groups[start] ?? []
            let balance = calculator.balance(of: moves, code: goal.currencyCode, exchange: currency.exchange)
            let total = money.approximateStrings(
                money.signedStrings(balance.deposited - balance.withdrawn, code: goal.currencyCode),
                if: balance.excludedCount > 0
            )
            
            return TotalGroup(
                id: "month-" + calendar.dayString(from: start),
                title: monthTitles.monthTitle(start, today: today),
                total: total,
                items: moves.map { moveItem(for: $0, goal: goal, incomes: incomes) }
            )
        }
    }
    
    private func subtitle(of goal: Goal, status: GoalStatus, monthly: Decimal?, today: Date) -> String? {
        switch status {
        case .completed:
            return goal.completedAt.map { String(format: L10n("Goals.completed.on"), dates.dayText($0, today: today)) }
        case .reached:
            return L10n("Goals.done")
        case .overdue:
            return L10n("Goals.overdue")
        case .saving:
            return pace.line(monthly: monthly, code: goal.currencyCode, due: goal.deadline, today: today)
        }
    }
    
    private func convertedText(for move: GoalMove, goal: Goal) -> String? {
        guard move.currencyCode != goal.currencyCode else { return nil }
        
        let amount = calculator.amount(of: move, in: goal.currencyCode, exchange: currency.exchange)
        return money.convertedText(amount, code: goal.currencyCode)
    }
}
