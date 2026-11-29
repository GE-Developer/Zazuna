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
    var done: (() -> Void)?
    var isEditing = false
    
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
        
        if isEditing, let done {
            ToolbarItemGroup(placement: .keyboard) {
                keyboardBar(done: done)
            }
        }
    }
    
    @ViewBuilder
    private func keyboardBar(done: @escaping () -> Void) -> some View {
        Button(titles.done, action: done)
        
        Spacer()
        
        Button(action: save) {
            Text(titles.save)
                .fontWeight(.semibold)
        }
        .tint(Color.zazuna.accent)
        .disabled(!canSave)
        .id(canSave)
    }
}
