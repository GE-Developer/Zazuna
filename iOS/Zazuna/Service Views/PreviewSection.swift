//
//  PreviewSection.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct PreviewSection<Row: View>: View {
    var hint: String?
    
    @ViewBuilder let row: Row
    
    var body: some View {
        Section {
            row
        } footer: {
            FormHint(text: hint)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
}
