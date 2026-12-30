//
//  Image + Debts.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

extension SystemImage {
    var repayment: Image {
        banknote
    }
    
    func debt(_ category: DebtCategory) -> Image {
        switch category {
        case .mortgage: house
        case .loan: bank
        case .carLoan: car
        case .card: card
        case .installment: cart
        case .study: graduationCap
        case .personal: people
        case .work: briefcase
        case .deposit: key
        case .other: document
        }
    }
}
