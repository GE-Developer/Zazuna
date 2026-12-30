//
//  PaymentItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct PaymentItem: Identifiable, Hashable {
    var id: UUID { payment.id }
    
    @MainActor
    var dueText: String {
        guard !payment.isArchived else { return L10n("PaymentDetail.inactive") }
        return duePeriod?.shortTitle ?? L10n("Due.finished")
    }
    
    let payment: Payment
    let amount: MoneyStrings
    
    let dueDate: Date?
    let duePeriod: DuePeriod?
}
