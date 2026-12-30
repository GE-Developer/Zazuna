//
//  LockedRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct LockedRow<Row: View>: View {
    var hasPadding = true
    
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
        paddedRow
            .blur(radius: Metrics.lockedBlur)
            .clipped()
            .padding(.horizontal, hasPadding ? 0 : -Metrics.cardInset)
    }
    
    @ViewBuilder
    private var paddedRow: some View {
        if hasPadding {
            row
                .rowPadding()
        } else {
            row
                .padding(.horizontal, Metrics.cardInset)
        }
    }
    
    private var lock: some View {
        Image.system.lock
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Color.zazuna.mainText)
            .padding(Metrics.spaceS)
            .background(Color.zazuna.groupBackground, in: .circle)
    }
}
