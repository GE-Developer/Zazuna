//
//  TrendsRangeViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class TrendsRangeViewModel {
    var paywall: PaywallReason?
    
    var first: Int {
        didSet { monthChanged(isFirst: true) }
    }
    
    var last: Int {
        didSet { monthChanged(isFirst: false) }
    }
    
    var months: [Int] {
        Array((current - lookback)...current)
    }
    
    var presets: [TrendsPreset] {
        TrendsPreset.allCases
    }
    
    var span: MonthSpan {
        MonthSpan(first: first, last: last)
    }
    
    var premiumHint: String? {
        isPremium ? nil : L10n("Trends.range.free")
    }
    
    var title: String {
        L10n("Trends.range.custom.title")
    }
    
    var fromTitle: String {
        L10n("Trends.range.from")
    }
    
    var toTitle: String {
        L10n("Trends.range.to")
    }
    
    var presetsTitle: String {
        L10n("Trends.range.presets")
    }
    
    private var formatter: CashflowFormatter {
        CashflowFormatter(locale: LanguageManager.shared.locale)
    }
    
    private var freeFirst: Int {
        calculator.freeSpan(current: current).first
    }
    
    let titles = CommonTitles()
    
    private let current: Int
    private let isPremium: Bool
    private let lookback: Int
    private let calculator = CashflowCalculator()
    private let maxLength = 24
    
    init(span: MonthSpan, current: Int, historyFirst: Int?, isPremium: Bool) {
        first = span.first
        last = span.last
        self.current = current
        self.isPremium = isPremium
        lookback = max(current - min(historyFirst ?? current, span.first), maxLength * 2)
    }
    
    func title(of month: Int) -> String {
        formatter.monthYear(calculator.start(ofMonth: month))
    }
    
    func title(of preset: TrendsPreset) -> String {
        preset.title
    }
    
    func isSelected(_ preset: TrendsPreset) -> Bool {
        preset.span(current: current) == span
    }
    
    func isLocked(_ preset: TrendsPreset) -> Bool {
        isLocked(month: preset.span(current: current).first)
    }
    
    func isLocked(month: Int) -> Bool {
        !isPremium && month < freeFirst
    }
    
    func select(_ preset: TrendsPreset) {
        guard !isLocked(preset) else {
            paywall = .trends
            return
        }
        
        let span = preset.span(current: current)
        first = span.first
        last = span.last
    }
    
    private func monthChanged(isFirst: Bool) {
        guard isLocked(month: isFirst ? first : last) else {
            keepLength(changedFirst: isFirst)
            return
        }
        
        paywall = .trends
        
        if isFirst {
            first = freeFirst
        } else {
            last = freeFirst
        }
    }
    
    private func keepLength(changedFirst: Bool) {
        if changedFirst {
            let fixed = min(max(last, first), first + maxLength - 1)
            if fixed != last { last = fixed }
        } else {
            let fixed = max(min(first, last), last - maxLength + 1)
            if fixed != first { first = fixed }
        }
    }
}
