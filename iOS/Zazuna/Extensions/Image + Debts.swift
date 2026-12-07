//
//  Image + Debts.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

extension SystemImage {
    var repayment: Image {
        Image(systemName: "banknote")
    }
    
    func debt(_ category: DebtCategory) -> Image {
        switch category {
        case .mortgage: Image(systemName: "house")
        case .loan: Image(systemName: "building.columns")
        case .carLoan: Image(systemName: "car")
        case .card: Image(systemName: "creditcard")
        case .installment: Image(systemName: "cart")
        case .study: Image(systemName: "graduationcap")
        case .personal: Image(systemName: "person.2")
        case .other: Image(systemName: "doc.text")
        }
    }
}
