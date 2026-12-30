//
//  BalanceItemFactory.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct BalanceItemFactory {
    var calendar = Calendar.zazuna
    
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    private var dates: SpendDateFormatter {
        Formatters.current.dates
    }
    
    func header(of summary: BalanceSummary?, baseCode: String) -> BalanceHeaderItem {
        guard let summary else {
            return BalanceHeaderItem(amount: dash(spoken: L10n("Balance.empty.spoken")), hasValue: false, footnote: nil)
        }
        
        let footnote = CostSummary.excludedText(count: summary.excludedCount)
        
        guard let amount = summary.amount else {
            return BalanceHeaderItem(amount: dash(spoken: L10n("Assets.noRate")), hasValue: false, footnote: footnote)
        }
        
        let shown = amount.rounded(fractionDigits: CurrencyDigits.fractionDigits(of: baseCode))
        let strings = money.minusStrings(money.trimmedStrings(shown, code: baseCode))
        return BalanceHeaderItem(amount: money.approximateStrings(strings, if: summary.isApproximate), hasValue: true, footnote: footnote)
    }
    
    func groups(of steps: [BalanceStep], baseCode: String, today: Date) -> [BalanceGroup] {
        let months = Dictionary(grouping: steps.reversed()) { calendar.monthStart(of: $0.record.day) }
        
        return months.keys.sorted { $0 > $1 }.map { start in
            BalanceGroup(
                id: "month-" + calendar.dayString(from: start),
                title: dates.monthTitle(start, today: today),
                items: (months[start] ?? []).map { row(of: $0, baseCode: baseCode, today: today) }
            )
        }
    }
    
    func row(of step: BalanceStep, baseCode: String, today: Date) -> BalanceRowItem {
        let record = step.record
        let title = step.isStart ? L10n("Balance.start") : L10n("Balance.adjustment")
        let subtitle = dateText(of: record, today: today)
        let amount = money.minusStrings(money.trimmedStrings(record.amount, code: record.currencyCode))
        let shown = step.difference?.rounded(fractionDigits: CurrencyDigits.fractionDigits(of: baseCode))
        let isApproximate = step.excludedCount > 0
        let difference: MoneyStrings? = step.isStart || shown == 0 ? nil : shown.map { signed($0, baseCode: baseCode, isApproximate: isApproximate) }
        let spokenDifference = difference.map { String(format: L10n("Balance.difference"), $0.spokenText) }
        
        return BalanceRowItem(
            record: record,
            isStart: step.isStart,
            title: title,
            subtitle: subtitle,
            amount: amount,
            difference: difference?.full,
            accessibilityLabel: [title, subtitle, amount.spokenText, spokenDifference]
                .compactMap { $0 }
                .joined(separator: ", ")
        )
    }
    
    func dateText(of record: BalanceRecord, today: Date) -> String {
        let style = Date.FormatStyle(locale: LanguageManager.shared.locale, calendar: calendar).day().month(.abbreviated).hour().minute()
        return record.createdAt.formatted(calendar.isDate(record.createdAt, equalTo: today, toGranularity: .year) ? style : style.year())
    }
    
    func differenceText(_ difference: Decimal, baseCode: String, isApproximate: Bool) -> String {
        String(format: L10n("Balance.difference"), signed(difference, baseCode: baseCode, isApproximate: isApproximate).full)
    }
    
    private func signed(_ difference: Decimal, baseCode: String, isApproximate: Bool) -> MoneyStrings {
        money.approximateStrings(money.signedStrings(difference, code: baseCode), if: isApproximate)
    }
    
    private func dash(spoken: String) -> MoneyStrings {
        var strings = MoneyStrings.noValue
        strings.spoken = spoken
        return strings
    }
}
