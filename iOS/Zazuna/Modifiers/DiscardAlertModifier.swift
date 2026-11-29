//
//  DiscardAlertModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct DiscardAlertModifier: ViewModifier {
    @Binding var isPresented: Bool
    
    let titles: FormTitles
    let discard: () -> Void
    
    func body(content: Content) -> some View {
        content
            .alert(titles.discardMessage, isPresented: $isPresented) {
                Button(titles.discard, role: .destructive, action: discard)
                Button(titles.cancel, role: .cancel) {}
            }
    }
}
