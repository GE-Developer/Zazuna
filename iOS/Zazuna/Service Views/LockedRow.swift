//
//  LockedRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct LockedRow<Row: View>: View {
    @ViewBuilder let row: Row
    
    var body: some View {
        content
            .overlay { lock }
            .contentShape(.rect)
    }
}

// MARK: - Builder
extension LockedRow {
    private var content: some View {
        row
            .rowPadding()
            .blur(radius: Metrics.lockedBlur)
            .clipped()
    }
    
    private var lock: some View {
        Image.system.lock
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Color.zazuna.mainText)
            .padding(8)
            .background(Color.zazuna.groupBackground, in: .circle)
    }
}
