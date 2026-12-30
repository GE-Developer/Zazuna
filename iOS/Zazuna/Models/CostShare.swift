//
//  CostShare.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct CostShare: Identifiable, Hashable {
    var isOther: Bool {
        id == Self.otherID
    }
    
    let id: String
    let title: String
    let color: ShareColor
    let amount: Decimal
    
    let fraction: Double
    let percent: Int
    
    static let otherID = "other"
}
