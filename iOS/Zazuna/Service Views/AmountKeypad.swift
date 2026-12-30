//
//  AmountKeypad.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AmountKeypad: View {
    let separator: String?
    let digits: [String]
    let insert: (String) -> Void
    let delete: () -> Void
    
    private let rows = [[1, 2, 3], [4, 5, 6], [7, 8, 9]]
    
    var body: some View {
        content
            .dynamicTypeSize(.large)
            .frame(maxWidth: 420)
            .padding(.horizontal)
            .padding(.vertical, Metrics.spaceM)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .environment(\.layoutDirection, .leftToRight)
    }
}

// MARK: - Builder
extension AmountKeypad {
    private var content: some View {
        VStack(spacing: Metrics.spaceS) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: Metrics.spaceS) {
                    ForEach(row, id: \.self) { key(digits[$0]) }
                }
            }
            
            lastRow
        }
    }
    
    private var lastRow: some View {
        HStack(spacing: Metrics.spaceS) {
            if let separator {
                key(separator)
            } else {
                Color.zazuna.clear
                    .frame(maxWidth: .infinity, maxHeight: Metrics.hitTarget)
            }
            
            key(digits[0])
            button(action: delete) { Image.system.backspace }
        }
    }
    
    private func key(_ symbol: String) -> some View {
        button(action: { insert(symbol) }) { Text(symbol) }
    }
    
    private func button<Label: View>(action: @escaping () -> Void, @ViewBuilder label: () -> Label) -> some View {
        Button(action: action) {
            label()
                .font(.title2)
                .foregroundStyle(Color.zazuna.mainText)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(Color.zazuna.groupBackground, in: .rect(cornerRadius: Metrics.smallRadius))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .pointerHighlight(.rect(cornerRadius: Metrics.smallRadius))
    }
}
