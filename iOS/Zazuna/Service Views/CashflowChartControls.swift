//
//  CashflowChartControls.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct CashflowChartControls {
    let lockedText: String?
    let lockedLabel: String
    let lockedHint: String
    let tap: (Date) -> Void
    let unlock: () -> Void
}
