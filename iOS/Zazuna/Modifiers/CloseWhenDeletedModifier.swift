//
//  CloseWhenDeletedModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct CloseWhenDeletedModifier: ViewModifier {
    @Environment(\.dismiss) private var dismiss
    
    let isDeleted: Bool
    
    func body(content: Content) -> some View {
        content
            .onChange(of: isDeleted) { closeIfDeleted() }
    }
}

// MARK: - Logic
extension CloseWhenDeletedModifier {
    private func closeIfDeleted() {
        guard isDeleted else { return }
        dismiss()
    }
}
