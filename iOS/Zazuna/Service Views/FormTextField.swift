//
//  FormTextField.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct FormTextField: View {
    let title: String
    var axis = Axis.horizontal
    let field: InputField
    
    @Binding var text: String
    
    @FocusState.Binding var focus: InputField?
    
    private let placeholder = ""
    
    var body: some View {
        content
            .onChange(of: text) { limitText() }
    }
}

// MARK: - Builder
extension FormTextField {
    private var content: some View {
        FormField(title: title) {
            TextField(placeholder, text: $text, axis: axis)
                .focused($focus, equals: field)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityLabel(title)
        }
    }
}

// MARK: - Logic
extension FormTextField {
    private func limitText() {
        guard let limit = field.limit, text.count > limit else { return }
        text = String(text.prefix(limit))
    }
}
