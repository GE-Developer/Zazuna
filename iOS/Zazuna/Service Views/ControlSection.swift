//
//  ControlSection.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct ControlSection<Control: View, Content: View>: View {
    @ViewBuilder let control: Control
    @ViewBuilder let content: Content
    
    var body: some View {
        Section {
            VStack(spacing: Metrics.controlGap) {
                control
                content
            }
            .frame(maxWidth: .infinity, minHeight: Metrics.minRowHeight, alignment: .top)
            .clearRow()
        }
    }
}
