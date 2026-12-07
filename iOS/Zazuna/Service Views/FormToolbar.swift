//
//  FormToolbar.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct FormToolbar: ToolbarContent {
    let titles: FormTitles
    let canSave: Bool
    var isCloseShown = true
    let close: () -> Void
    let save: () -> Void
    
    var body: some ToolbarContent {
        if isCloseShown {
            ToolbarItem(placement: .cancellationAction) {
                Button(action: close) {
                    IconLabel(title: titles.close, image: Image.system.close)
                }
                .keyboardShortcut(.cancelAction)
            }
        }
        
        ToolbarItem(placement: .confirmationAction) {
            Button(action: save) {
                IconLabel(title: titles.save, image: Image.system.checkmark)
            }
            .tint(Color.zazuna.accent)
            .disabled(!canSave)
            .keyboardShortcut(.return, modifiers: .command)
        }
    }
}
