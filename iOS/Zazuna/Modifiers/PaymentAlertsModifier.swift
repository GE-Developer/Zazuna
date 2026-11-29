//
//  PaymentAlertsModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct PaymentAlertsModifier: ViewModifier {
    let actions: PaymentActions
    
    func body(content: Content) -> some View {
        content
            .deleteAlert(actions.deletion, message: actions.deleteMessage, action: actions.delete)
            .changeErrorAlert(actions.changes)
    }
}
