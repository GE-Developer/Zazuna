//
//  ClosableSheetModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct ClosableSheetModifier<Sheet: View>: ViewModifier {
    @Binding var isPresented: Bool
    
    let closeTitle: String
    
    @ViewBuilder let sheet: () -> Sheet
    
    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $isPresented) {
                NavigationStack {
                    sheet()
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                CloseButton(title: closeTitle)
                            }
                        }
                }
                .barStyle()
                .trackedSheet()
                .adaptiveDetents()
            }
    }
}
