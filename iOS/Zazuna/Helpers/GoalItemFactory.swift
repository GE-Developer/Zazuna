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
    
    func item(for goal: Goal, today: Date) -> GoalItem {
        item(for: goal, moves: store.moves(of: goal.id), today: today)
    }
    
    func item(for goal: Goal, moves: [GoalMove], today: Date) -> GoalItem {
        let balance = calculator.balance(of: moves, code: goal.currencyCode, exchange: currency.convert)
        return item(for: goal, balance: balance, today: today)
    }
    
    func item(for goal: Goal, balance: GoalBalance, today: Date) -> GoalItem {
        let saved = balance.saved
        let status = status(of: goal, saved: saved, today: today)
        let monthly = status == .saving ? calculator.monthlyNeed(of: goal, saved: saved, today: today) : nil
        let progress = calculator.progress(of: goal, saved: saved)
        let strings = approximate(money.roundedStrings(saved, code: goal.currencyCode), if: balance.excludedCount > 0)
        let targetText = goal.target.map { String(format: L10n("Goals.of"), money.roundedStrings($0, code: goal.currencyCode).full) }
        let subtitle = subtitle(of: goal, status: status, monthly: monthly, today: today)
        let percentText = progress.map(percent.ratioString)
        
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
        let note = move.note.split(whereSeparator: \.isNewline).joined(separator: " ")
        let title = spendItem?.title ?? (note.isEmpty ? move.kind.title : note)
        let subtitle = income.map { String(format: L10n("Goals.fromIncome"), money.trimmedStrings($0.amount, code: $0.currencyCode).full) }
            ?? (note.isEmpty ? nil : move.kind.title)
        let amount = money.signedStrings(move.kind.sign * move.amount, code: move.currencyCode)
        let convertedText = convertedText(for: move, goal: goal)
        
        return GoalMoveItem(
            move: move,
            income: income,
            category: spendItem?.category,
            color: spendItem?.color ?? (move.kind == .deposit ? .income : .category(index: nil)),
            title: title,
            subtitle: subtitle,
            amount: amount,
            accessibilityLabel: [title, subtitle, amount.full, convertedText].compactMap(\.self).joined(separator: ", "),
            convertedText: convertedText
        )
    }
    
    func groups(of moves: [GoalMove], goal: Goal, today: Date) -> [GoalMoveGroup] {
        let calendar = Calendar.zazuna
        let linked = moves.contains { $0.incomeID != nil }
        let incomes = linked ? Dictionary(self.incomes.allSpends().map { ($0.id, $0) }) { first, _ in first } : [:]
        let groups = Dictionary(grouping: moves) { calendar.dateInterval(of: .month, for: $0.day)?.start ?? $0.day }
        
        return groups.keys.sorted(by: >).map { start in
            let moves = groups[start] ?? []
            let balance = calculator.balance(of: moves, code: goal.currencyCode, exchange: currency.convert)
            let total = approximate(
                money.signedStrings(balance.deposited - balance.withdrawn, code: goal.currencyCode),
                if: balance.excludedCount > 0
            )
            
            return GoalMoveGroup(
                id: "month-" + calendar.dayString(from: start),
                title: monthTitles.monthTitle(start, today: today),
                total: total,
                items: moves.map { moveItem(for: $0, goal: goal, incomes: incomes) }
            )
        }
    }
    
    func monthlyText(_ amount: Decimal, code: String) -> String {
        String(format: L10n("Goals.monthly"), money.roundedStrings(amount, code: code).full)
    }
    
    func deadlineText(_ deadline: Date, today: Date) -> String {
        String(format: L10n("Goals.by"), dates.dayText(deadline, today: today))
    }
    
    private func status(of goal: Goal, saved: Decimal, today: Date) -> GoalStatus {
        if goal.isCompleted { return .completed }
        if calculator.isReached(goal, saved: saved) { return .reached }
        if calculator.isOverdue(goal, saved: saved, today: today) { return .overdue }
        return .saving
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
            let pace = monthly.map { monthlyText($0, code: goal.currencyCode) }
            let deadline = goal.deadline.map { deadlineText($0, today: today) }
            guard let pace, let deadline else { return pace ?? deadline }
            return String(format: L10n("Goals.pace"), pace, deadline)
        }
    }
    
    private func convertedText(for move: GoalMove, goal: Goal) -> String? {
        guard move.currencyCode != goal.currencyCode else { return nil }
        
        guard let amount = calculator.amount(of: move, in: goal.currencyCode, exchange: currency.convert) else {
            return L10n("Assets.noRate")
        }
        
        return String(format: L10n("Assets.converted"), money.strings(amount, code: goal.currencyCode).rounded)
    }
    
    private func approximate(_ strings: MoneyStrings, if isApproximate: Bool) -> MoneyStrings {
        guard isApproximate else { return strings }
        
        return MoneyStrings(
            full: String(format: L10n("Assets.converted"), strings.full),
            rounded: String(format: L10n("Assets.converted"), strings.rounded),
            compact: String(format: L10n("Assets.converted"), strings.compact)
        )
    }
}
