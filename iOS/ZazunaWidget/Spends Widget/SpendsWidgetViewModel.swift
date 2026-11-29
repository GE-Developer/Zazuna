//
//  SpendsWidgetViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct SpendsWidgetViewModel {
    let title: String
    let amount: MoneyStrings
    let totalText: String
    let totalShortText: String
    let totalMoney: String?
    let regularTitle: String
    let regularAmount: MoneyStrings
    let rows: [(slice: SpendSlice, amount: MoneyStrings)]
    let isEmpty: Bool
    
    let addURL = DeepLink.spend.url
    let journalURL = DeepLink.spends.url
    
    init(schedule: WidgetSchedule) {
        let totals = schedule.spendTotals
        let locale = LanguageManager.shared.locale
        let money = MoneyFormatter(locale: locale)
        let code = schedule.baseCode
        let dates = SpendDateFormatter(calendar: schedule.calendar, locale: locale)
        let totalStrings = money.roundedStrings(totals.total, code: code)
        let total = totalStrings.rounded
        
        title = dates.monthTitle(totals.month, today: schedule.today)
        amount = money.roundedStrings(totals.spent, code: code)
        totalText = totals.spent == 0 ? L10n("Spends.Empty.title") : String(format: L10n("Widget.Spends.total"), total)
        totalShortText = totals.spent == 0 ? L10n("Spends.Empty.month") : String(format: L10n("Widget.Spends.total.short"), total)
        totalMoney = totals.spent == 0 ? nil : totalStrings.compact
        regularTitle = L10n("Widget.Spends.regular")
        regularAmount = money.roundedStrings(totals.regular, code: code)
        rows = totals.slices.map { (slice: $0, amount: money.roundedStrings($0.amount, code: code)) }
        isEmpty = totals.spent == 0
    }
}
