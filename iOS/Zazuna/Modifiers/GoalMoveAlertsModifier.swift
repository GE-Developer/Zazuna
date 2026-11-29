//
//  GoalMoveAlertsModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct GoalMoveAlertsModifier: ViewModifier {
    let actions: GoalMoveActions
    
    func body(content: Content) -> some View {
        content
            .deleteAlert(actions.deletion, message: actions.deleteMessage, action: actions.delete)
            .changeErrorAlert(actions.changes)
    }
}
