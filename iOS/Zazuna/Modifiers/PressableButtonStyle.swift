//
//  PressableButtonStyle.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct PressableButtonStyle: ButtonStyle {
    var scale = Metrics.pressScale
    
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .pressFeedback(configuration.isPressed, scale: scale)
    }
}

extension ButtonStyle where Self == PressableButtonStyle {
    static var pressable: PressableButtonStyle {
        PressableButtonStyle()
    }
    
    static var pressableWide: PressableButtonStyle {
        PressableButtonStyle(scale: Metrics.pressScaleWide)
    }
    
    static var pressableText: PressableButtonStyle {
        PressableButtonStyle(scale: 1)
    }
}
