//
//  BalanceFormModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct BalanceFormModifier: ViewModifier {
    @Binding var draft: BalanceDraft?
    
    func body(content: Content) -> some View {
        content
            .sheet(item: $draft) { draft in
                SheetStack { BalanceFormView(draft: draft) }
            }
    }
}
