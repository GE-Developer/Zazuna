//
//  HeaderAmount.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct HeaderAmount: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    let money: MoneyStrings
    var color = Color.zazuna.mainText
    
    var body: some View {
        MoneyLabel(money: money)
            .font(.largeTitle.bold())
            .monospacedDigit()
            .foregroundStyle(color)
            .contentTransition(reduceMotion ? .opacity : .numericText())
            .padding(.horizontal, Metrics.spaceM)
    }
}
