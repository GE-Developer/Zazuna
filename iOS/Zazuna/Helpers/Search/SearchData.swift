//
//  SearchData.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct SearchData: Sendable {
    let spends: [Spend]
    let incomes: [Spend]
    let payments: [Payment]
    let categories: [PaymentCategory]
    let currency: CurrencySnapshot
    var categoryNames: [UUID: String] = [:]
}

extension SearchData {
    init(_ snapshot: AssistantSnapshot) {
        self.init(
            spends: snapshot.spends,
            incomes: snapshot.incomes,
            payments: snapshot.payments,
            categories: snapshot.categories,
            currency: snapshot.currency,
            categoryNames: snapshot.categoryNames
        )
    }
}
