//
//  SpendItemFactory.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct SpendItemFactory {
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    private let currency = CurrencyManager.shared
    private let categoryStore = CategoryStore.shared
    private let totals = MonthTotals()
    private let calculator = SpendCalculator()
    private let goalMoves = GoalMoveStore.shared
    
    func days(of spends: [Spend], today: Date, shares: ShareGroup = ShareGroup()) -> [TotalGroup<SpendItem>] {
        let groups = Dictionary(grouping: spends, by: \.day)
        let dates = Formatters.current.dates
        
        return groups.keys.sorted(by: >).map { day in
            let spends = groups[day] ?? []
            let kind = spends.first?.kind ?? .spending
            
            return TotalGroup(
                id: Calendar.zazuna.dayString(from: day),
                title: dates.dayTitle(day, today: today),
                total: amount(totals.summary(of: spends).amount, kind: kind, code: currency.baseCode),
                items: spends.map { item(for: $0, shares: shares) }
            )
        }
    }
    
    func item(for spend: Spend, shares: ShareGroup = ShareGroup()) -> SpendItem {
        let category = category(of: spend)
        let categoryTitle = category?.title ?? PaymentCategory.noCategoryTitle
        let note = spend.note.singleLine
        let title = note.isEmpty ? categoryTitle : note
        let isDuplicate = note == categoryTitle && spend.planID == nil
        let subtitle = note.isEmpty || isDuplicate ? nil : categoryTitle
        let amount = amount(spend.amount, kind: spend.kind, code: spend.currencyCode)
        let convertedText = convertedText(for: spend)
        let spoken = spend.kind == .income ? spokenIncome(spend) : amount.full
        let setAsideText = setAsideText(for: spend)
        
        return SpendItem(
            subtitle: subtitle,
            accessibilityLabel: [title, subtitle, spoken, convertedText, setAsideText].compactMap(\.self).joined(separator: ", "),
            spend: spend,
            category: category,
            color: shares.color(of: category?.id.uuidString, or: color(of: category)),
            title: title,
            amount: amount,
            convertedText: convertedText,
            setAsideText: setAsideText
        )
    }
    
    func category(of spend: Spend) -> PaymentCategory? {
        calculator.category(of: spend, in: categoryStore.categories)
    }
    
    func color(of category: PaymentCategory?) -> ShareColor {
        .category(index: category?.colorIndex)
    }
    
    func amount(_ amount: Decimal, kind: JournalKind, code: String) -> MoneyStrings {
        switch kind {
        case .spending: money.trimmedStrings(amount, code: code)
        case .income: money.signedStrings(amount, code: code)
        }
    }
    
    private func setAsideText(for spend: Spend) -> String? {
        guard spend.kind == .income else { return nil }
        
        let amount = goalMoves.openParts(ofIncome: spend.id).reduce(0) { $0 + $1.amount }
        guard amount > 0 else { return nil }
        return String(format: L10n("Goals.setAside"), money.trimmedStrings(amount, code: spend.currencyCode).full)
    }
    
    private func spokenIncome(_ spend: Spend) -> String {
        String(format: L10n("Ledger.a11y.income"), money.trimmedStrings(spend.amount, code: spend.currencyCode).full)
    }
    
    private func convertedText(for spend: Spend) -> String? {
        guard spend.currencyCode != currency.baseCode else { return nil }
        return money.convertedText(totals.baseAmount(of: spend), code: currency.baseCode)
    }
}
