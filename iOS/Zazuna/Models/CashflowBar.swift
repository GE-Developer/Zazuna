//
//  CashflowBar.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct CashflowBar: Identifiable, Hashable {
    let id: String
    let month: Date
    let group: String
    let value: Double
    let color: ShareColor?
    var isSetAside = false
}
