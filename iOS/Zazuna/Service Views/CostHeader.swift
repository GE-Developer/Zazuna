//
//  CostHeader.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct CostHeader<Caption: View, Footer: View>: View {
    let title: String
    let amount: MoneyStrings
    var shares: [CostShare] = []
    var focus: ShareFocus?
    var amountColor = Color.zazuna.mainText
    var amountValue: String?
    var hasFooter = true
    var isHeading = false
    
    @ViewBuilder let caption: Caption
    @ViewBuilder let footer: Footer
    
    private let footerHeight: CGFloat = 26
    
    var body: some View {
        content
            .frame(maxWidth: .infinity)
    }
}

// MARK: - Builder
extension CostHeader {
    private var content: some View {
        VStack(spacing: 0) {
            total
            
            caption
                .padding(.top, Metrics.spaceS)
            
            chart
            
            footerLine
        }
    }
    
    private var total: some View {
        HeaderAmount(money: amount, color: amountColor)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(focus?.amountLabel(title, in: shares) ?? title)
            .accessibilityValue(amountValue ?? amount.full)
            .accessibilityAddTraits(isHeading ? .isHeader : [])
    }
    
    @ViewBuilder
    private var chart: some View {
        if let focus {
            ShareChart(shares: shares, focus: focus)
                .padding(.top, Metrics.spaceM)
        }
    }
    
    @ViewBuilder
    private var footerLine: some View {
        if hasFooter {
            footer
                .font(.footnote)
                .foregroundStyle(Color.zazuna.mainText)
                .multilineTextAlignment(.center)
                .frame(minHeight: footerHeight)
                .padding(.horizontal, Metrics.cardInset)
                .padding(.top, Metrics.spaceS)
                .padding(.bottom, footerSlack)
        }
    }
}

// MARK: - Logic
extension CostHeader {
    private var footerSlack: CGFloat {
        (Metrics.hitTarget - footerHeight) / 2
    }
}
