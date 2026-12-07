//
//  ShareGroupFactory.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct ShareGroupFactory {
    private var otherTitle: String {
        L10n("Payments.Section.noCategory")
    }
    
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
        let summary = { (payments: [Payment]) in
            totals.summary(of: payments, mode: mode, period: period, today: today, convert: currency.convertToBase)
        }
        let slices = Dictionary(grouping: payments) { categoryStore.category(of: $0) }.map { category, payments in
            (
                id: category?.id.uuidString ?? CostShare.otherID,
                title: category?.title ?? otherTitle,
                color: ShareColor.category(index: category?.colorIndex),
                amount: summary(payments).amount
            )
        }
        
        return ShareGroup(shares: shareCalculator.shares(slices, otherTitle: otherTitle), summary: summary(payments))
    }
    
    func plans(_ plans: [IncomePlan], period: CostPeriod, today: Date) -> ShareGroup {
        let summary = { (plans: [IncomePlan]) in
            totals.summary(of: plans, period: period, today: today, convert: currency.convertToBase)
        }
        let slices = Dictionary(grouping: plans) { categoryStore.category(of: $0) }.map { category, plans in
            (
                id: category?.id.uuidString ?? CostShare.otherID,
                title: category?.title ?? otherTitle,
                color: ShareColor.category(index: category?.colorIndex),
                amount: summary(plans).amount
            )
        }
        
        return ShareGroup(shares: shareCalculator.shares(slices, otherTitle: otherTitle), summary: summary(plans))
    }
    
    func journal(_ spends: [Spend]) -> ShareGroup {
        let slices = monthSlices.categories(of: spends).map {
            (id: $0.id, title: $0.title, color: ShareColor.category(index: $0.colorIndex), amount: $0.amount)
        }
        
        return ShareGroup(shares: shareCalculator.shares(slices, otherTitle: otherTitle), summary: monthTotals.summary(of: spends))
    }
    
    func assets(_ assets: [Asset]) -> ShareGroup {
        let values = assetCalculator.values(of: assets, convert: currency.convertToBase)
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
            summary: assetCalculator.summary(of: assets, convert: currency.convertToBase)
        )
    }
    
    func goals(_ items: [GoalItem]) -> ShareGroup {
        var summary = CostSummary()
        let slices = items.compactMap { item -> ShareCalculator.Slice? in
            guard let amount = currency.convertToBase(item.savedAmount, from: item.goal.currencyCode) else {
                summary.excludedCount += 1
                return nil
            }
            
            summary.amount += amount
            return (id: item.goal.id.uuidString, title: item.goal.name, color: item.color, amount: amount)
        }
        
        return ShareGroup(
            shares: shareCalculator.shares(slices, otherTitle: L10n("Goals.others"), excluding: ShareColor.goalExcluded),
            summary: summary
        )
    }
    
    func debts(_ items: [DebtItem]) -> ShareGroup {
        var summary = CostSummary()
        let slices = items.compactMap { item -> ShareCalculator.Slice? in
            guard let amount = currency.convertToBase(item.leftAmount, from: item.debt.currencyCode) else {
                summary.excludedCount += 1
                return nil
            }
            
            summary.amount += amount
            return (id: item.debt.id.uuidString, title: item.debt.name, color: item.color, amount: amount)
        }
        
        return ShareGroup(
            shares: shareCalculator.shares(slices, otherTitle: L10n("Goals.others"), excluding: ShareColor.goalExcluded),
            summary: summary
        )
    }
    
    func ledger(_ entries: [AssetEntry], code: String) -> ShareGroup {
        ledgerCalculator.shareGroup(
            of: entries,
            code: code,
            otherTitle: AssetEntryCategory.other.title,
            title: { $0.title },
            exchange: currency.convert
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
}
