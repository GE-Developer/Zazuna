//
//  IncomeItemFactory.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct IncomeItemFactory {
    
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    private var calendar: Calendar {
        .zazuna
    }
    
    private var dates: IncomeDateFormatter {
        Formatters.current.incomeDates
    }
    
    private let categoryStore = CategoryStore.shared
    private let schedule = IncomeScheduleCalculator()
    private let choices = GoalSplitChoices()
    
    func item(for expectation: ExpectedIncome, today: Date) -> ExpectedItem {
        let plan = expectation.plan
        let amount = amount(of: plan)
        let categoryTitle = setAsideText(of: plan) ?? category(of: plan)?.title ?? L10n("Payments.Section.noCategory")
        let subtitle = dates.whenText(expectation.date, today: today)
        
        return ExpectedItem(
            expectation: expectation,
            title: plan.name,
            subtitle: subtitle,
            isOverdue: expectation.date < calendar.startOfDay(for: today),
            amount: amount,
            categoryTitle: categoryTitle,
            accessibilityLabel: [plan.name, subtitle, amount.spokenText, categoryTitle].joined(separator: ", "),
            markLabel: String(format: L10n("Income.mark.a11y"), "\(plan.name), \(amount.full)")
        )
    }
    
    func item(for plan: IncomePlan, received: [Spend], today: Date, shares: ShareGroup = ShareGroup()) -> IncomePlanItem {
        let category = category(of: plan)
        
        return IncomePlanItem(
            plan: plan,
            category: category,
            color: shares.color(of: category?.id.uuidString, or: .category(index: category?.colorIndex)),
            amount: amount(of: plan),
            cycleText: plan.cycle.title,
            dueText: dueText(of: plan, received: received, today: today)
        )
    }
    
    func setAsideText(of plan: IncomePlan) -> String? {
        guard !plan.goalSplits.isEmpty else { return nil }
        
        let amount = choices.ruleShares(plan.goalSplits, amount: plan.amount, code: plan.currencyCode).reduce(0) { $0 + $1.amount }
        guard amount > 0 else { return nil }
        return String(format: L10n("Goals.setAside"), money.trimmedStrings(amount, code: plan.currencyCode).full)
    }
    
    func category(of plan: IncomePlan) -> PaymentCategory? {
        categoryStore.category(of: plan)
    }
    
    func amount(of plan: IncomePlan) -> MoneyStrings {
        guard let amount = plan.amount else { return .unpriced }
        return money.trimmedStrings(amount, code: plan.currencyCode)
    }
    
    func dueText(of plan: IncomePlan, received: [Spend], today: Date) -> String {
        guard !plan.isArchived else { return L10n("PaymentDetail.inactive") }
        
        let next = schedule.nextDate(of: plan, received: received, today: today)
        return next.map { DuePeriod(from: today, to: $0).shortTitle } ?? L10n("Due.finished")
    }
    
    func status(_ status: IncomeStatus) -> String {
        switch status {
        case .expected: L10n("Income.status.expected")
        case .received: L10n("Income.status.received")
        case .receivedOther: L10n("Income.status.receivedOther")
        case .skipped: L10n("Income.status.skipped")
        case .missed: L10n("Income.status.missed")
        }
    }
    
    func amount(of entry: IncomeHistoryEntry) -> MoneyStrings {
        guard let amount = entry.amount else { return .unpriced }
        
        switch entry.status {
        case .received, .receivedOther: return money.signedStrings(amount, code: entry.currencyCode)
        case .expected, .skipped, .missed: return money.trimmedStrings(amount, code: entry.currencyCode)
        }
    }
}
