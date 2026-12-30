//
//  ShareGroupFactory.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct ShareGroupFactory {
    private typealias Holding = (id: String, title: String, color: ShareColor, amount: Decimal, code: String)
    
    private let categoryStore = CategoryStore.shared
    private let currency = CurrencyManager.shared
    private let totals = TotalsCalculator()
    private let monthTotals = MonthTotals()
    private let monthSlices = MonthSlices()
    private let spendFactory = SpendItemFactory()
    private let assetCalculator = AssetCalculator()
    private let shareCalculator = ShareCalculator()
    private let ledgerCalculator = AssetLedgerCalculator()
    
    func payments(_ payments: [Payment], mode: CostMode, period: CostPeriod, today: Date) -> ShareGroup {
        categoryGroup(of: payments, categoryOf: { categoryStore.category(of: $0) }) { payments in
            totals.summary(of: payments, mode: mode, period: period, today: today, convert: currency.conversion)
        }
    }
    
    func plans(_ plans: [IncomePlan], period: CostPeriod, today: Date) -> ShareGroup {
        categoryGroup(of: plans, categoryOf: { categoryStore.category(of: $0) }) { plans in
            totals.summary(of: plans, period: period, today: today, convert: currency.conversion)
        }
    }
    
    func journal(_ spends: [Spend]) -> ShareGroup {
        let slices = monthSlices.categories(of: spends).map {
            (id: $0.id, title: $0.title, color: ShareColor.category(index: $0.colorIndex), amount: $0.amount)
        }
        
        return ShareGroup(
            shares: shareCalculator.shares(slices, otherTitle: PaymentCategory.noCategoryTitle),
            summary: monthTotals.summary(of: spends)
        )
    }
    
    func assets(_ assets: [Asset]) -> ShareGroup {
        let values = assetCalculator.values(of: assets, convert: currency.conversion)
        let slices = Dictionary(grouping: values, by: \.asset.category).map { category, values in
            (
                id: categoryID(of: category) ?? CostShare.otherID,
                title: category.title,
                color: ShareColor.asset(category),
                amount: values.reduce(0) { $0 + $1.amount }
            )
        }
        
        return ShareGroup(
            shares: shareCalculator.shares(slices, otherTitle: AssetCategory.other.title),
            summary: assetCalculator.summary(of: assets, convert: currency.conversion)
        )
    }
    
    func goals(_ items: [GoalItem]) -> ShareGroup {
        holdingGroup(items.map { item -> Holding in
            (id: item.goal.id.uuidString, title: item.goal.name, color: item.color, amount: item.savedAmount, code: item.goal.currencyCode)
        })
    }
    
    func debts(_ items: [DebtItem]) -> ShareGroup {
        holdingGroup(items.map { item -> Holding in
            (id: item.debt.id.uuidString, title: item.debt.name, color: item.color, amount: item.leftAmount, code: item.debt.currencyCode)
        })
    }
    
    func ledger(_ entries: [AssetEntry], code: String) -> ShareGroup {
        ledgerCalculator.shareGroup(
            of: entries,
            code: code,
            otherTitle: AssetEntryCategory.other.title,
            title: { $0.title },
            exchange: currency.exchange
        )
    }
    
    func categoryID(of payment: Payment) -> String? {
        categoryStore.category(of: payment)?.id.uuidString
    }
    
    func categoryID(of plan: IncomePlan) -> String? {
        categoryStore.category(of: plan)?.id.uuidString
    }
    
    func categoryID(of spend: Spend) -> String? {
        spendFactory.category(of: spend)?.id.uuidString
    }
    
    func categoryID(of category: AssetCategory) -> String? {
        category == .other ? nil : category.id
    }
    
    private func categoryGroup<Item>(
        of items: [Item],
        categoryOf: (Item) -> PaymentCategory?,
        summary: ([Item]) -> CostSummary
    ) -> ShareGroup {
        let slices = Dictionary(grouping: items, by: categoryOf).map { category, items in
            (
                id: category?.id.uuidString ?? CostShare.otherID,
                title: category?.title ?? PaymentCategory.noCategoryTitle,
                color: ShareColor.category(index: category?.colorIndex),
                amount: summary(items).amount
            )
        }
        
        return ShareGroup(shares: shareCalculator.shares(slices, otherTitle: PaymentCategory.noCategoryTitle), summary: summary(items))
    }
    
    private func holdingGroup(_ holdings: [Holding]) -> ShareGroup {
        var summary = CostSummary()
        let slices = holdings.compactMap { holding -> ShareCalculator.Slice? in
            let amount = currency.convertToBase(holding.amount, from: holding.code)
            summary.add(converted: amount)
            return amount.map { (id: holding.id, title: holding.title, color: holding.color, amount: $0) }
        }
        
        return ShareGroup(
            shares: shareCalculator.shares(slices, otherTitle: L10n("Goals.others"), excluding: ShareColor.goalExcluded),
            summary: summary
        )
    }
}
