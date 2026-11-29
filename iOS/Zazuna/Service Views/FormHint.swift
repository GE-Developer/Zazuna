//
//  FormHint.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct FormHint: View {
    let text: String?
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension FormHint {
    @ViewBuilder
    private var content: some View {
        if let text {
            Text(text)
                .foregroundStyle(Color.zazuna.secondaryText)
        }
    }
}
