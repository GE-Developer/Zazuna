//
//  DebtAlertsModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct DebtAlertsModifier: ViewModifier {
    let actions: DebtActions
    
    func body(content: Content) -> some View {
        content
            .deleteAlert(actions.deletion, message: actions.deleteMessage, action: actions.delete)
            .changeErrorAlert(actions.changes)
    }
}
