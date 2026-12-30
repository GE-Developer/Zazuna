//
//  OptionalDateRows.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct OptionalDateRows: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    let title: String
    let dateTitle: String
    let summary: String?
    var range = Date.distantPast...
    
    @Binding var isOn: Bool
    @Binding var date: Date
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension OptionalDateRows {
    @ViewBuilder
    private var content: some View {
        Toggle(title, isOn: $isOn.animation(.zazuna(reduceMotion: reduceMotion)))
            .rowHeight(.field)
        
        if isOn {
            DatePicker(selection: $date, in: range, displayedComponents: .date) {
                label
            }
            .rowHeight(.field)
        }
    }
    
    private var label: some View {
        VStack(alignment: .leading, spacing: Metrics.spaceXXS) {
            Text(dateTitle)
            
            if let summary {
                Text(summary)
                    .font(.footnote)
                    .foregroundStyle(Color.zazuna.secondaryText)
                    .contentTransition(reduceMotion ? .opacity : .numericText())
            }
        }
    }
}
