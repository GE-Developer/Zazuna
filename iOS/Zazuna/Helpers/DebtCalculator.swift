//
//  DebtCalculator.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct DebtCalculator {
    var calendar = Calendar.zazuna
    
    private let paceMonths = 3
    
    func repaid(by payments: [DebtPayment]) -> Decimal {
        payments.reduce(0) { $0 + $1.amount }
    }
    
    func monthlyRepayments(_ payments: [DebtPayment], today: Date) -> Decimal {
        let start = calendar.date(byAdding: .month, value: -paceMonths, to: today) ?? today
        return repaid(by: payments.filter { $0.day >= start }) / Decimal(paceMonths)
    }
    
    func left(of debt: Debt, repaid: Decimal) -> Decimal {
        max(debt.amount - repaid, 0)
    }
    
    func leftShare(of debt: Debt, repaid: Decimal) -> Double? {
        guard debt.amount > 0 else { return nil }
        return min(max((left(of: debt, repaid: repaid) / debt.amount).double, 0), 1)
    }
    
    func isRepaid(_ debt: Debt, repaid: Decimal) -> Bool {
        debt.amount > 0 && repaid >= debt.amount
    }
    
    func isOverdue(_ debt: Debt, repaid: Decimal, today: Date) -> Bool {
        guard let dueDate = debt.dueDate, !isRepaid(debt, repaid: repaid) else { return false }
        return calendar.startOfDay(for: dueDate) < calendar.startOfDay(for: today)
    }
    
    func status(of debt: Debt, repaid: Decimal, today: Date) -> DebtStatus {
        if isRepaid(debt, repaid: repaid) { return .repaid }
        if isOverdue(debt, repaid: repaid, today: today) { return .overdue }
        return .repaying
    }
    
    func monthlyNeed(of debt: Debt, repaid: Decimal, today: Date) -> Decimal? {
        guard debt.kind == .borrowed, let dueDate = debt.dueDate, !isOverdue(debt, repaid: repaid, today: today) else { return nil }
        
        let rest = left(of: debt, repaid: repaid)
        guard rest > 0 else { return nil }
        return rest / Decimal(calendar.monthCount(until: dueDate, today: today))
    }
    
    func repaidDay(of debt: Debt, payments: [DebtPayment]) -> Date? {
        guard debt.amount > 0 else { return nil }
        
        var repaid: Decimal = 0
        
        for payment in payments.sorted(by: { ($0.day, $0.createdAt) < ($1.day, $1.createdAt) }) {
            repaid += payment.amount
            
            if repaid >= debt.amount {
                return payment.day
            }
        }
        
        return nil
    }
    
    func sorted(_ debts: [Debt], repaid: [UUID: Decimal], today: Date) -> [Debt] {
        debts.sorted { first, second in
            let firstOverdue = isOverdue(first, repaid: repaid[first.id] ?? 0, today: today)
            let secondOverdue = isOverdue(second, repaid: repaid[second.id] ?? 0, today: today)
            guard firstOverdue == secondOverdue else { return firstOverdue }
            
            return (first.dueDate ?? .distantFuture, first.createdAt) < (second.dueDate ?? .distantFuture, second.createdAt)
        }
    }
    
    func sortedByRepayment(_ debts: [Debt], payments: (UUID) -> [DebtPayment]) -> [Debt] {
        debts
            .map { (debt: $0, day: repaidDay(of: $0, payments: payments($0.id)) ?? $0.createdAt) }
            .sorted { $0.day > $1.day }
            .map(\.debt)
    }
}
