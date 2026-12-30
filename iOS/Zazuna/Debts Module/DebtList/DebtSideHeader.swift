//
//  DebtSideHeader.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct DebtSideHeader: View {
    let side: DebtSideViewModel
    var isFirst = true
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension DebtSideHeader {
    private var content: some View {
        let header = side.header
        
        return CostHeader(
            title: header.title,
            amount: header.amount,
            shares: header.shares,
            focus: isFirst || header.shares.count > 1 ? header.focus : nil,
            hasFooter: isFirst || !header.notes.isEmpty,
            isHeading: true
        ) {
            CostCaption(title: header.title)
                .accessibilityHidden(true)
        } footer: {
            CostFooter(notes: header.notes) {
                if let needText = side.needText {
                    Text(needText)
                }
            }
        }
    }
}
