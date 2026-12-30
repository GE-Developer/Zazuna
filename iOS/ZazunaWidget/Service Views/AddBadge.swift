//
//  AddBadge.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import WidgetKit

struct AddBadge: View {
    let title: String
    
    var body: some View {
        Image.system.addCircle
            .font(.system(size: 30, weight: .semibold))
            .foregroundStyle(Color.zazuna.accent)
            .widgetAccentable()
            .accessibilityLabel(title)
    }
}
