//
//  DebtItemFactory.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct DebtItemFactory {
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
    
    private let store = DebtStore.shared
    private let calculator = DebtCalculator()
    
    func item(for debt: Debt, today: Date) -> DebtItem {
        item(for: debt, payments: store.payments(of: debt.id), today: today)
    }
    
    func item(for debt: Debt, payments: [DebtPayment], today: Date) -> DebtItem {
        item(for: debt, repaid: calculator.repaid(by: payments), today: today)
    }
    
    func item(for debt: Debt, repaid: Decimal, today: Date) -> DebtItem {
        let status = calculator.status(of: debt, repaid: repaid, today: today)
        let leftAmount = calculator.left(of: debt, repaid: repaid)
        let monthly = status == .repaying ? calculator.monthlyNeed(of: debt, repaid: repaid, today: today) : nil
        let progress = calculator.leftShare(of: debt, repaid: repaid)
        let left = money.trimmedStrings(leftAmount, code: debt.currencyCode)
        let totalText = debt.amount > 0 ? String(format: L10n("Debts.of"), money.trimmedStrings(debt.amount, code: debt.currencyCode).full) : nil
        let leftText = L10n("Debts.left") + " " + [left.full, totalText].compactMap(\.self).joined(separator: " ")
        let subtitle = subtitle(of: debt, status: status, monthly: monthly, today: today)
        let percentText = progress.map(percent.ratioString)
        
        return DebtItem(
            color: store.color(of: debt.id),
            debt: debt,
            left: left,
            leftAmount: leftAmount,
            status: status,
            accessibilityLabel: [debt.name, leftText, percentText, subtitle]
                .compactMap(\.self)
                .joined(separator: ", "),
            totalText: totalText,
            subtitle: subtitle,
            progress: status == .repaid ? nil : progress,
            monthlyNeed: monthly
        )
    }
    
    func paymentItem(for payment: DebtPayment) -> DebtPaymentItem {
        let note = payment.note.split(whereSeparator: \.isNewline).joined(separator: " ")
        let kind = L10n("Debts.payment")
        let title = note.isEmpty ? kind : note
        let subtitle = note.isEmpty ? nil : kind
        let amount = money.trimmedStrings(payment.amount, code: payment.currencyCode)
        
        return DebtPaymentItem(
            payment: payment,
            title: title,
            subtitle: subtitle,
            amount: amount,
            accessibilityLabel: [title, subtitle, amount.full].compactMap(\.self).joined(separator: ", ")
        )
    }
    
    func groups(of payments: [DebtPayment], debt: Debt, today: Date) -> [DebtPaymentGroup] {
        let calendar = Calendar.zazuna
        let groups = Dictionary(grouping: payments) { calendar.dateInterval(of: .month, for: $0.day)?.start ?? $0.day }
        
        return groups.keys.sorted(by: >).map { start in
            let payments = groups[start] ?? []
            
            return DebtPaymentGroup(
                id: "month-" + calendar.dayString(from: start),
                title: monthTitles.monthTitle(start, today: today),
                total: money.trimmedStrings(calculator.repaid(by: payments), code: debt.currencyCode),
                items: payments.map { paymentItem(for: $0) }
            )
        }
    }
    
    func monthlyText(_ amount: Decimal, code: String) -> String {
        String(format: L10n("Goals.monthly"), money.roundedStrings(amount, code: code).full)
    }
    
    func dueText(_ date: Date, today: Date) -> String {
        String(format: L10n("Goals.by"), dates.dayText(date, today: today))
    }
    
    private func subtitle(of debt: Debt, status: DebtStatus, monthly: Decimal?, today: Date) -> String? {
        switch status {
        case .repaid:
            return L10n("Debts.repaid")
        case .overdue:
            return L10n("Goals.overdue")
        case .repaying:
            guard let dueDate = debt.dueDate else { return L10n("Debts.due.none") }
            
            let due = dueText(dueDate, today: today)
            guard let monthly else { return due }
            return String(format: L10n("Goals.pace"), monthlyText(monthly, code: debt.currencyCode), due)
        }
    }
}
