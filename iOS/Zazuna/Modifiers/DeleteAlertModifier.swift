//
//  DeleteAlertModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct DeleteAlertModifier<Item>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    @Bindable var request: DeleteRequest<Item>
    
    let message: @MainActor (Item) -> String
    let action: @MainActor (Item) -> Void
    
    func body(content: Content) -> some View {
        content
            .alert(request.title, isPresented: $request.isPresented, presenting: request.item) { item in
                Button(request.title, role: .destructive) { delete(item) }
                Button(request.cancelTitle, role: .cancel) {}
            } message: { item in
                Text(message(item))
            }
    }
}

// MARK: - Logic
extension DeleteAlertModifier {
    private func delete(_ item: Item) {
        withAnimation(.zazuna(reduceMotion: reduceMotion)) {
            action(item)
        }
    }
}
