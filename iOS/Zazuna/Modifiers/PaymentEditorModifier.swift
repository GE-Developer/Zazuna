//
//  PaymentEditorModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct PaymentEditorModifier: ViewModifier {
    @Bindable var actions: PaymentActions
    
    func body(content: Content) -> some View {
        content
            .sheet(item: $actions.paymentToEdit) { payment in
                SheetStack {
                    PaymentFormView(payment: payment, isNew: false) {
                        actions.paymentToEdit = nil
                    }
                }
            }
            .sheet(item: $actions.paidPeriod) { period in
                SheetStack { PaidAmountView(payment: period.payment, date: period.date) }
                    .adaptiveDetents()
            }
    }
}
