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
    
    private var percent: PercentFormatter {
        Formatters.current.percent
    }
    
    private var monthTitles: SpendDateFormatter {
        Formatters.current.dates
    }
    
    private let store = DebtStore.shared
    private let calculator = DebtCalculator()
    private let pace = PaceFormatter()
    
    func item(for debt: Debt, today: Date, namesSide: Bool = false) -> DebtItem {
        item(for: debt, payments: store.payments(of: debt.id), today: today, namesSide: namesSide)
    }
    
    func item(for debt: Debt, payments: [DebtPayment], today: Date, namesSide: Bool = false) -> DebtItem {
        item(for: debt, repaid: calculator.repaid(by: payments), today: today, namesSide: namesSide)
    }
    
    func item(for debt: Debt, repaid: Decimal, today: Date, namesSide: Bool = false) -> DebtItem {
        let status = calculator.status(of: debt, repaid: repaid, today: today)
        let leftAmount = calculator.left(of: debt, repaid: repaid)
        let monthly = status == .repaying ? calculator.monthlyNeed(of: debt, repaid: repaid, today: today) : nil
        let progress = calculator.leftShare(of: debt, repaid: repaid)
        let left = money.trimmedStrings(leftAmount, code: debt.currencyCode)
        let totalText = debt.amount > 0 ? String(format: L10n("Debts.of"), money.trimmedStrings(debt.amount, code: debt.currencyCode).full) : nil
        let leftText = debt.kind.leftTitle + " " + [left.full, totalText].compactMap(\.self).joined(separator: " ")
        let dueText = dueText(of: debt, status: status, monthly: namesSide ? nil : monthly, today: today)
        let details = [namesSide ? debt.kind.title : nil, dueText].compactMap(\.self)
        let percentText = progress.map { percent.ratioString($0) }
        
        return DebtItem(
            color: store.color(of: debt),
            debt: debt,
            left: left,
            leftAmount: leftAmount,
            status: status,
            accessibilityLabel: ([debt.name, leftText, percentText].compactMap(\.self) + details).joined(separator: ", "),
            totalText: totalText,
            subtitle: details.joined(separator: "\n"),
            progress: status == .repaid ? nil : progress,
            monthlyNeed: monthly
        )
    }
    
    func paymentItem(for payment: DebtPayment) -> DebtPaymentItem {
        let note = payment.note.singleLine
        let kind = L10n("Debts.payment")
        let title = note.isEmpty ? kind : note
        let subtitle = note.isEmpty ? nil : kind
        let amount = money.trimmedStrings(payment.amount, code: payment.currencyCode)
        
        return DebtPaymentItem(
            subtitle: subtitle,
            accessibilityLabel: [title, subtitle, amount.full].compactMap(\.self).joined(separator: ", "),
            payment: payment,
            title: title,
            amount: amount
        )
    }
    
    func groups(of payments: [DebtPayment], debt: Debt, today: Date) -> [TotalGroup<DebtPaymentItem>] {
        let calendar = Calendar.zazuna
        let groups = Dictionary(grouping: payments) { calendar.monthStart(of: $0.day) }
        
        return groups.keys.sorted(by: >).map { start in
            let payments = groups[start] ?? []
            
            return TotalGroup(
                id: "month-" + calendar.dayString(from: start),
                title: monthTitles.monthTitle(start, today: today),
                total: money.trimmedStrings(calculator.repaid(by: payments), code: debt.currencyCode),
                items: payments.map { paymentItem(for: $0) }
            )
        }
    }
    
    private func dueText(of debt: Debt, status: DebtStatus, monthly: Decimal?, today: Date) -> String? {
        switch status {
        case .repaid:
            return L10n("Debts.repaid")
        case .overdue:
            return L10n("Goals.overdue")
        case .repaying:
            guard let dueDate = debt.dueDate else { return L10n("Debts.due.none") }
            return pace.line(monthly: monthly, code: debt.currencyCode, due: dueDate, today: today)
        }
    }
}
