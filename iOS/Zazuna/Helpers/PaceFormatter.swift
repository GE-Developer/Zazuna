//
//  PaceFormatter.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct PaceFormatter {
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    private var dates: IncomeDateFormatter {
        Formatters.current.incomeDates
    }
    
    func monthly(_ amount: Decimal, code: String) -> String {
        String(format: L10n("Goals.monthly"), money.roundedStrings(amount, code: code).full)
    }
    
    func due(_ date: Date, today: Date) -> String {
        String(format: L10n("Goals.by"), dates.dayText(date, today: today))
    }
    
    func line(monthly: Decimal?, code: String, due: Date?, today: Date) -> String? {
        let pace = monthly.map { self.monthly($0, code: code) }
        let deadline = due.map { self.due($0, today: today) }
        guard let pace, let deadline else { return pace ?? deadline }
        return String(format: L10n("Goals.pace"), pace, deadline)
    }
    
    func need(_ needs: [Decimal], code: String) -> String? {
        guard !needs.isEmpty else { return nil }
        return String(format: L10n("Goals.need"), money.roundedStrings(needs.reduce(0, +), code: code).full)
    }
    
    func summary(months: Int, monthly: Decimal?, code: String) -> String {
        let period = L10n("\(months) Goals.months")
        guard let monthly else { return period }
        return period + "\n" + self.monthly(monthly, code: code)
    }
}
