//
//  TrackedSheetModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct TrackedSheetModifier: ViewModifier {
    @Environment(\.dismiss) private var dismiss
    
    private let router = AppRouter.shared
    
    func body(content: Content) -> some View {
        content
            .environment(\.isSheetContent, true)
            .onAppear(perform: router.sheetAppeared)
            .onDisappear(perform: router.sheetDisappeared)
            .onChange(of: router.dismissCount) { dismiss() }
    }
}
