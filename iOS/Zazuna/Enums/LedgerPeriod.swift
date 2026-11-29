//
//  LedgerPeriod.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum LedgerPeriod: Hashable {
    case month(Date)
    case year(Date)
    case all
}
