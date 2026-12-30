//
//  FlowTileView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct FlowTileView: View {
    let tile: FlowTile
    var clearHint = ""
    var clear: (() -> Void)?
    
    private let setAsideOpacity = 0.45
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension FlowTileView {
    @ViewBuilder
    private var content: some View {
        if let clear {
            Button(action: clear) {
                label
            }
            .buttonStyle(.pressable)
            .accessibilityHint(clearHint)
        } else {
            label
        }
    }
    
    private var label: some View {
        VStack(alignment: .leading, spacing: Metrics.spaceXXS) {
            HStack(spacing: Metrics.labelGap) {
                FlowMarkerView(marker: tile.marker, color: tile.color)
                
                Text(tile.heading)
                    .fitsOneLine()
                
                if tile.isClearable {
                    Image.system.close
                        .font(.caption2.weight(.bold))
                        .accessibilityHidden(true)
                }
            }
            .font(.footnote.weight(.medium))
            .foregroundStyle(Color.zazuna.secondaryText)
            
            MoneyLabel(money: tile.amount)
                .font(.headline)
                .monospacedDigit()
                .foregroundStyle(tile.isIncome ? Color.zazuna.income : Color.zazuna.mainText)
            
            if let note = tile.note {
                HStack(spacing: Metrics.labelGap) {
                    FlowMarkerView(marker: tile.marker, color: tile.color)
                        .opacity(setAsideOpacity)
                    
                    Text(note)
                        .fitsOneLine()
                }
                .font(.caption)
                .foregroundStyle(Color.zazuna.secondaryText)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}
