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
                NavigationStack {
                    PaymentFormView(payment: payment, isNew: false) {
                        actions.paymentToEdit = nil
                    }
                }
                .barStyle()
                .trackedSheet()
            }
            .sheet(item: $actions.paidPeriod) { period in
                NavigationStack {
                    PaidAmountView(payment: period.payment, date: period.date)
                }
                .barStyle()
                .trackedSheet()
                .adaptiveDetents()
            }
    }
}
