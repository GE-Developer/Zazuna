//
//  RowBackground.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct RowBackground: View {
    let position: RowPosition
    var color = Color.zazuna.groupBackground
    
    var body: some View {
        shape
            .fill(color)
            .cascadeFade()
    }
}

// MARK: - Logic
extension RowBackground {
    private var shape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(
            topLeadingRadius: position.roundsTop ? radius : 0,
            bottomLeadingRadius: position.roundsBottom ? radius : 0,
            bottomTrailingRadius: position.roundsBottom ? radius : 0,
            topTrailingRadius: position.roundsTop ? radius : 0,
            style: .continuous
        )
    }
    
    private var radius: CGFloat {
        #if compiler(>=6.2)
        if #available(iOS 26, *) {
            return Metrics.sectionRadius
        }
        #endif
        
        return 0
    }
}
