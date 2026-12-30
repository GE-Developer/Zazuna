//
//  ExpandMark.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct ExpandMark: View {
    var font = Font.caption.weight(.semibold)
    
    var body: some View {
        Image.system.expand
            .font(font)
            .foregroundStyle(Color.zazuna.secondaryText)
            .accessibilityHidden(true)
    }
}
