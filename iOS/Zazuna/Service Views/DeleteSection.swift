//
//  DeleteSection.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct DeleteSection: View {
    let title: String
    let action: @MainActor () -> Void
    
    var body: some View {
        Section {
            Button(title, role: .destructive, action: action)
                .foregroundStyle(Color.zazuna.destructive)
                .frame(maxWidth: .infinity)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
}
