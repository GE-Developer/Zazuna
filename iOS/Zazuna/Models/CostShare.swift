//
//  CostShare.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct CostShare: Identifiable, Hashable {
    let id: String
    let title: String
    let color: ShareColor
    let amount: Decimal
    
    let fraction: Double
    let percent: Int
    
    var isOther: Bool {
        id == Self.otherID
    }
    
    static let otherID = "other"
}
