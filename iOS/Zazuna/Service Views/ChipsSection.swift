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
    var isPlain = false
    
    @ViewBuilder let chips: Chips
    @ViewBuilder let accessory: Accessory
    
    var body: some View {
        Section {
            FormField(title: title) {
                chips
                
                if isPlain {
                    FormHint(text: hint)
                        .font(.footnote)
                }
            } accessory: {
                accessory
            }
        } footer: {
            if !isPlain {
                FormHint(text: hint)
            }
        }
        .listRowBackground(isPlain ? Color.zazuna.clear : Color.zazuna.groupBackground)
        .listRowInsets(isPlain ? plainInsets : nil)
    }
}

extension ChipsSection where Accessory == EmptyView {
    init(title: String, hint: String? = nil, isPlain: Bool = false, @ViewBuilder chips: () -> Chips) {
        self.init(title: title, hint: hint, isPlain: isPlain, chips: chips) { EmptyView() }
    }
}

// MARK: - Logic
extension ChipsSection {
    private var plainInsets: EdgeInsets {
        EdgeInsets(top: Metrics.rowInset, leading: 0, bottom: 0, trailing: 0)
    }
}
