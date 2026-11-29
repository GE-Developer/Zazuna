//
//  DetailToolbar.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct DetailToolbar<Actions: View>: ToolbarContent {
    let editTitle: String
    let menuTitle: String
    let edit: () -> Void
    
    @ViewBuilder let actions: Actions
    
    var body: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            menu
        }
        
        ToolbarItem(placement: .topBarTrailing) {
            editButton
        }
    }
}

// MARK: - Builder
extension DetailToolbar {
    private var menu: some View {
        Menu {
            actions
        } label: {
            IconLabel(title: menuTitle, image: Image.system.more)
        }
    }
    
    private var editButton: some View {
        Button(action: edit) {
            IconLabel(title: editTitle, image: Image.system.edit)
        }
    }
}
