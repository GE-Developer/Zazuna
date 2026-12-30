//
//  BalanceDraft.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct BalanceDraft: Identifiable, Hashable {
    let id: UUID
    let record: BalanceRecord?
    let isStart: Bool
    let amount: Decimal?
    let currencyCode: String
    let computed: Decimal?
    let isApproximate: Bool
}
