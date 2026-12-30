//
//  NoteSection.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct NoteSection<Extra: View>: View {
    let title: String
    var hint: String?
    
    @Binding var text: String
    
    @FocusState.Binding var focus: InputField?
    
    @ViewBuilder let extra: Extra
    
    var body: some View {
        Section {
            FormTextField(title: title, axis: .vertical, field: .note, text: $text, focus: $focus)
            extra
        } footer: {
            FormHint(text: hint)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
}

extension NoteSection where Extra == EmptyView {
    init(title: String, hint: String? = nil, text: Binding<String>, focus: FocusState<InputField?>.Binding) {
        self.init(title: title, hint: hint, text: text, focus: focus) { EmptyView() }
    }
}
