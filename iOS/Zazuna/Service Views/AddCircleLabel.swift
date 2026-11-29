//
//  AddCircleLabel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AddCircleLabel: View {
    var body: some View {
        Image.system.plus
            .font(.title2.weight(.semibold))
            .foregroundStyle(Color.zazuna.onAccent)
            .frame(width: Metrics.addButton, height: Metrics.addButton)
            .background(Color.zazuna.accent, in: .circle)
            .shadow(color: Color.zazuna.shadow, radius: 12, y: 6)
            .contentShape(.circle)
    }
}
