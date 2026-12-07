//
//  DebtPaymentAlertsModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct DebtPaymentAlertsModifier: ViewModifier {
    let actions: DebtPaymentActions
    
    func body(content: Content) -> some View {
        content
            .deleteAlert(actions.deletion, message: actions.deleteMessage, action: actions.delete)
            .changeErrorAlert(actions.changes)
            .paywall(Bindable(actions).paywall)
    }
}
