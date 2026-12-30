//
//  ActionRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct ActionRow<Content: View, Items: View>: View {
    let deleteTitle: String
    let open: @MainActor () -> Void
    let delete: @MainActor () -> Void
    
    @ViewBuilder let content: Content
    @ViewBuilder let menu: Items
    
    var body: some View {
        button
            .swipeActions { DeleteButton(title: deleteTitle, action: delete).tint(Color.zazuna.destructive) }
            .contextMenu {
                menu
                DeleteButton(title: deleteTitle, role: .destructive, action: delete)
            }
            .listRowInsets(EdgeInsets())
    }
}

// MARK: - Builder
extension ActionRow {
    private var button: some View {
        Button(action: open) {
            content
                .rowPadding()
        }
    }
}
