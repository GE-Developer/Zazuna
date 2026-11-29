//
//  FitsOneLineModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct FitsOneLineModifier: ViewModifier {
    let scale: CGFloat
    
    func body(content: Content) -> some View {
        content
            .lineLimit(1)
            .minimumScaleFactor(scale)
    }
}

extension View {
    func fitsOneLine(scale: CGFloat = Metrics.textScale) -> some View {
        modifier(FitsOneLineModifier(scale: scale))
    }
}
