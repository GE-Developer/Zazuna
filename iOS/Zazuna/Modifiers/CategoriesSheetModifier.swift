//
//  CategoriesSheetModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct CategoriesSheetModifier: ViewModifier {
    @Binding var isPresented: Bool
    
    let kind: CategoryKind
    let onCreate: (UUID) -> Void
    
    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $isPresented) {
                SheetStack { CategoriesView(kind: kind, onCreate: onCreate) }
                    .adaptiveDetents()
                    .presentationSizing(.form)
            }
    }
}
