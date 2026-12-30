//
//  SearchToolbarButton.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct SearchToolbarButton: ToolbarContent {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    
    let title: String
    let isAvailable: Bool
    let action: @MainActor () -> Void
    
    var body: some ToolbarContent {
        content
    }
}

// MARK: - Builder
extension SearchToolbarButton {
    @ToolbarContentBuilder
    private var content: some ToolbarContent {
        if horizontalSizeClass != .regular && isAvailable {
            ToolbarItem(placement: .topBarTrailing) {
                IconButton(title: title, image: Image.system.search, action: action)
            }
        }
    }
}
