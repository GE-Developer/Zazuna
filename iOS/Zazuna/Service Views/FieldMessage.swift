//
//  FieldMessage.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct FieldMessage: View {
    let text: String
    var isError = false
    var alignment = TextAlignment.leading
    
    var body: some View {
        content
            .onAppear { announce() }
            .onChange(of: text) { announce() }
    }
}

// MARK: - Builder
extension FieldMessage {
    private var content: some View {
        HStack(alignment: .firstTextBaseline, spacing: Metrics.spaceXS) {
            if isError {
                Image.system.fieldError
                    .accessibilityHidden(true)
            }
            Text(text)
                .multilineTextAlignment(alignment)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.footnote)
        .foregroundStyle(isError ? Color.zazuna.destructive : Color.zazuna.secondaryText)
        .frame(maxWidth: .infinity, alignment: alignment == .center ? .center : .leading)
    }
}

// MARK: - Logic
extension FieldMessage {
    private func announce() {
        guard isError else { return }
        AccessibilityNotification.Announcement(text).post()
    }
}
