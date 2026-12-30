//
//  DetailToolbar.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct DetailToolbar<Actions: View>: ToolbarContent {
    let titles: CommonTitles
    let edit: @MainActor () -> Void
    let delete: @MainActor () -> Void
    
    @ViewBuilder let actions: Actions
    
    var body: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            MoreMenu(titles: titles, delete: delete) { actions }
        }
        
        ToolbarItem(placement: .topBarTrailing) {
            IconButton(title: titles.edit, image: Image.system.edit, action: edit)
        }
    }
}
