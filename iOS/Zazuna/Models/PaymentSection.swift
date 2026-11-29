//
//  PaymentSection.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct PaymentSection: Identifiable, Hashable {
    let id: String
    let title: String
    let color: ShareColor?
    let items: [PaymentItem]
}
