//
//  SheetStack.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct SheetStack<Root: View>: View {
    @ViewBuilder let root: Root
    
    var body: some View {
        NavigationStack {
            root
        }
        .barStyle()
        .trackedSheet()
    }
}
