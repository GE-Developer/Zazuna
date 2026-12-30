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
    let isSetAside: Bool
    
    init(id: String, month: Date, group: String, value: Double, color: ShareColor?, isSetAside: Bool = false) {
        self.id = id
        self.month = month
        self.group = group
        self.value = value
        self.color = color
        self.isSetAside = isSetAside
    }
}
