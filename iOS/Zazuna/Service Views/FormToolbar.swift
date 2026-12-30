//
//  FormToolbar.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct FormToolbar: ToolbarContent {
    let titles: CommonTitles
    let canSave: Bool
    var hasChanges = false
    let close: @MainActor () -> Void
    let save: @MainActor () -> Void
    
    var body: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            IconButton(title: titles.close, image: Image.system.close, action: close)
                .keyboardShortcut(hasChanges ? nil : .cancelAction)
        }
        
        ToolbarItem(placement: .confirmationAction) {
            IconButton(title: titles.save, image: Image.system.checkmark, action: save)
                .tint(Color.zazuna.accent)
                .disabled(!canSave)
                .keyboardShortcut(.return, modifiers: .command)
        }
    }
}
