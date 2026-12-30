//
//  PauseNotice.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct PauseNotice: View {
    let title: String
    let hint: String
    let action: @MainActor () -> Void
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension PauseNotice {
    @ViewBuilder
    private var content: some View {
        Button(action: action) {
            SettingsRow(title: title, image: Image.system.activity(isActive: false))
        }
        
        Text(hint)
            .font(.footnote)
            .foregroundStyle(Color.zazuna.secondaryText)
            .multilineTextAlignment(.leading)
            .padding(.vertical, Metrics.spaceXS)
    }
}
