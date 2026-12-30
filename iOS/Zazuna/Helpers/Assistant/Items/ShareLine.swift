//
//  ShareLine.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ShareLine {
    let id: String
    let title: String
    let kind: CategoryKind?
    let category: PaymentCategory?
    let amount: Decimal
    let route: RecordsRoute?
}
