//
//  MonthSlices.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct MonthSlices {
    let regularID = "regular"
    
    private let categoryStore = CategoryStore.shared
    private let currency = CurrencyManager.shared
    private let calculator = SpendCalculator()
    
    func slices(of spends: [Spend], regular: Decimal) -> [SpendSlice] {
        [SpendSlice(id: regularID, title: L10n("Spends.payments"), colorIndex: nil, amount: regular)] + categories(of: spends)
    }
    
    func categories(of spends: [Spend]) -> [SpendSlice] {
        calculator
            .groups(of: spends, categories: categoryStore.categories, baseCode: currency.baseCode, convert: currency.convertToBase)
            .map { group in
                SpendSlice(
                    id: group.category?.id.uuidString ?? CostShare.otherID,
                    title: group.category?.title ?? L10n("Payments.Section.noCategory"),
                    colorIndex: group.category?.colorIndex,
                    amount: group.summary.amount
                )
            }
            .sorted { $0.amount == $1.amount ? $0.title < $1.title : $0.amount > $1.amount }
    }
    
    func color(of slice: SpendSlice) -> ShareColor {
        slice.id == regularID ? .payment(hex: nil) : .category(index: slice.colorIndex)
    }
}
