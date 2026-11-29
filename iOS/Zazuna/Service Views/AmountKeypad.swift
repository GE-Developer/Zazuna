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
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .environment(\.layoutDirection, .leftToRight)
    }
}

// MARK: - Builder
extension AmountKeypad {
    private var content: some View {
        VStack(spacing: 8) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 8) {
                    ForEach(row, id: \.self) { key(digits[$0]) }
                }
            }
            
            lastRow
        }
    }
    
    private var lastRow: some View {
        HStack(spacing: 8) {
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
                .background(Color.zazuna.groupBackground, in: .rect(cornerRadius: 10))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .pointerHighlight(.rect(cornerRadius: 10))
    }
}
