//
//  SearchRecordList.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct SearchRecordList: Equatable, Sendable {
    let refs: [TargetRef]
    let total: Decimal
    let income: Decimal?
    let isIncome: Bool
    let missingRates: Int
    let baseCode: String
}
