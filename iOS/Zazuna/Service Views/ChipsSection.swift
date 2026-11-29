//
//  ChipsSection.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct ChipsSection<Chips: View, Accessory: View>: View {
    let title: String
    var hint: String?
    
    @ViewBuilder let chips: Chips
    @ViewBuilder let accessory: Accessory
    
    var body: some View {
        Section {
            FormField(title: title) {
                chips
            } accessory: {
                accessory
            }
        } footer: {
            FormHint(text: hint)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
}

extension ChipsSection where Accessory == EmptyView {
    init(title: String, hint: String? = nil, @ViewBuilder chips: () -> Chips) {
        self.init(title: title, hint: hint, chips: chips) { EmptyView() }
    }
}
