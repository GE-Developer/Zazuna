//
//  AssistantButton.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AssistantButton: View {
    let title: String
    let action: @MainActor () -> Void
    
    var body: some View {
        IconButton(title: title, image: Image.system.ai, action: action)
    }
}
