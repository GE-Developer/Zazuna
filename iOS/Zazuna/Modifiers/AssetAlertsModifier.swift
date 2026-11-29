//
//  AssetAlertsModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AssetAlertsModifier: ViewModifier {
    let actions: AssetActions
    
    func body(content: Content) -> some View {
        content
            .deleteAlert(actions.deletion, message: actions.deleteMessage, action: actions.delete)
            .changeErrorAlert(actions.changes)
    }
}
