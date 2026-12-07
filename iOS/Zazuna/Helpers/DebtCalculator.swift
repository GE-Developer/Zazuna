//
//  DebtCalculator.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct DebtCalculator {
    var calendar = Calendar.zazuna
    
    func repaid(by payments: [DebtPayment]) -> Decimal {
        payments.reduce(0) { $0 + $1.amount }
    }
    
    func left(of debt: Debt, repaid: Decimal) -> Decimal {
        max(debt.amount - repaid, 0)
    }
    
    func leftShare(of debt: Debt, repaid: Decimal) -> Double? {
        guard debt.amount > 0 else { return nil }
        return min(max(NSDecimalNumber(decimal: left(of: debt, repaid: repaid) / debt.amount).doubleValue, 0), 1)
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
    
    func monthCount(until date: Date, today: Date) -> Int {
        let start = calendar.dateComponents([.year, .month], from: today)
        let end = calendar.dateComponents([.year, .month], from: date)
        let months = ((end.year ?? 0) - (start.year ?? 0)) * 12 + (end.month ?? 0) - (start.month ?? 0)
        return max(months, 1)
    }
    
    func monthlyNeed(of debt: Debt, repaid: Decimal, today: Date) -> Decimal? {
        guard let dueDate = debt.dueDate, !isOverdue(debt, repaid: repaid, today: today) else { return nil }
        
        let rest = left(of: debt, repaid: repaid)
        guard rest > 0 else { return nil }
        return rest / Decimal(monthCount(until: dueDate, today: today))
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
            
            switch (first.dueDate, second.dueDate) {
            case let (first?, second?) where first != second: return first < second
            case (.some, .none): return true
            case (.none, .some): return false
            default: return first.createdAt < second.createdAt
            }
        }
    }
}
