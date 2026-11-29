//
//  EmptyStateModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct EmptyStateModifier<EmptyState: View>: ViewModifier {
    let isEmpty: Bool
    let emptyState: EmptyState
    
    func body(content: Content) -> some View {
        ZStack {
            if isEmpty {
                ViewThatFits(in: .vertical) {
                    emptyState
                    ScrollView { emptyState }
                        .scrollIndicators(.never)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            } else {
                content
            }
        }
    }
}
