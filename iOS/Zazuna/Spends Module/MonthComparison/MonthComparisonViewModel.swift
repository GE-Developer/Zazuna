//
//  MonthComparisonViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class MonthComparisonViewModel {
    var month: Date
    
    var months: [Date] {
        comparable.months(today: today)
    }
    
    var hasPrevious: Bool {
        comparable.hasData(before: month, today: today)
    }
    
    var rows: [ComparisonRow] {
        let current = slices(of: month)
        let previous = slices(of: previousMonth)
        let ids = current.map(\.id) + previous.map(\.id).filter { id in !current.contains { $0.id == id } }
        
        return ids.compactMap { id in
            guard let slice = current.first(where: { $0.id == id }) ?? previous.first(where: { $0.id == id }) else { return nil }
            
            let now = (current.first { $0.id == id }?.amount ?? 0).rounded
            let before = (previous.first { $0.id == id }?.amount ?? 0).rounded
            
            return ComparisonRow(
                id: id,
                title: slice.title,
                category: UUID(uuidString: id).flatMap(categoryStore.category),
                isRegular: id == monthSlices.regularID,
                color: monthSlices.color(of: slice),
                amount: strings(now),
                change: change(from: before, to: now)
            )
        }
    }
    
    var totalTitle: String {
        title(of: month)
    }
    
    var totalAmount: MoneyStrings {
        strings(total(of: month).amount)
    }
    
    var footer: String? {
        let now = total(of: month)
        let comparison = hasPrevious ? comparison(with: now) : nil
        let lines = [comparison, now.footerText].compactMap(\.self)
        return lines.isEmpty ? nil : lines.joined(separator: "\n")
    }
    
    var title: String {
        L10n("Compare.title")
    }
    
    var monthTitle: String {
        L10n("Spends.month")
    }
    
    var emptyTitle: String {
        L10n("Compare.Empty.title")
    }
    
    var emptyMessage: String {
        String(format: L10n("Compare.Empty.message"), name(of: previousMonth))
    }
    
    private var today = Date.now
    
    private var currentMonth: Date {
        calendar.dateInterval(of: .month, for: today)?.start ?? today
    }
    
    private var previousMonth: Date {
        calendar.date(byAdding: .month, value: -1, to: month) ?? month
    }
    
    private var calendar: Calendar {
        .zazuna
    }
    
    private var dates: SpendDateFormatter {
        Formatters.current.dates
    }
    
    private let store = SpendStore.shared
    private let categoryStore = CategoryStore.shared
    private let currency = CurrencyManager.shared
    private let totals = MonthTotals()
    private let monthSlices = MonthSlices()
    private let comparable = ComparableMonths()
    
    init(month: Date) {
        let months = ComparableMonths().months(today: .now)
        self.month = months.contains(month) ? month : months.first ?? month
    }
    
    func title(of month: Date) -> String {
        dates.monthTitle(month, today: today)
    }
    
    private func name(of month: Date) -> String {
        dates.monthName(month, today: today)
    }
    
    private func total(of month: Date) -> CostSummary {
        totals.outgoing(inMonthOf: month, today: today)
    }
    
    private func slices(of month: Date) -> [SpendSlice] {
        let regular = totals.regular(inMonthOf: month, today: today).amount
        return monthSlices.slices(of: store.spends(inMonthOf: month), regular: regular)
    }
    
    private func comparison(with now: CostSummary) -> String {
        let difference = now.amount.rounded - total(of: previousMonth).amount.rounded
        let previousName = name(of: previousMonth)
        let amount = strings(abs(difference)).rounded
        let isOngoing = month == currentMonth
        
        if difference == 0 {
            return String(format: L10n(isOngoing ? "Compare.soFar.same" : "Compare.same"), previousName)
        }
        
        let key = switch (difference < 0, isOngoing) {
        case (true, true): "Compare.soFar.less"
        case (true, false): "Compare.less"
        case (false, true): "Compare.soFar.more"
        case (false, false): "Compare.more"
        }
        
        return String(format: L10n(String.LocalizationValue(key)), amount, previousName)
    }
    
    private func change(from before: Decimal, to now: Decimal) -> String {
        guard before > 0 || now == 0 else { return L10n("Compare.new") }
        guard now != before else { return L10n("Compare.noChange") }
        
        let money = Formatters.current.money.signedString(now - before, code: currency.baseCode)
        guard before > 0 else { return money }
        
        let percent = Formatters.current.percent.signedString(NSDecimalNumber(decimal: (now - before) / before).doubleValue)
        return "\(money) (\(percent))"
    }
    
    private func strings(_ amount: Decimal) -> MoneyStrings {
        Formatters.current.money.roundedStrings(amount, code: currency.baseCode)
    }
}
