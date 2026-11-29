//
//  CostHeader.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct CostHeader<Caption: View, Footer: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    let title: String
    let amount: MoneyStrings
    var shares: [CostShare] = []
    var focus: ShareFocus?
    var topInset = Metrics.cardInset
    var amountColor = Color.zazuna.mainText
    var amountValue: String?
    
    @ViewBuilder let caption: Caption
    @ViewBuilder let footer: Footer
    
    private let footerHeight: CGFloat = 26
    private let footerGap: CGFloat = 8
    
    var body: some View {
        content
            .frame(maxWidth: .infinity)
            .listRowInsets(EdgeInsets(top: topInset, leading: 0, bottom: Metrics.blockSpacing, trailing: 0))
            .listRowSeparator(.hidden)
            .listRowBackground(Color.zazuna.clear)
    }
}

// MARK: - Builder
extension CostHeader {
    private var content: some View {
        VStack(spacing: 0) {
            total
            
            caption
                .padding(.top, 8)
            
            chart
            
            footer
                .font(.footnote)
                .foregroundStyle(Color.zazuna.mainText)
                .multilineTextAlignment(.center)
                .frame(minHeight: footerHeight)
                .padding(.horizontal, Metrics.cardInset)
                .padding(.top, footerGap)
        }
    }
    
    private var total: some View {
        MoneyLabel(money: amount)
            .font(.largeTitle.bold())
            .fontDesign(.monospaced)
            .foregroundStyle(amountColor)
            .contentTransition(reduceMotion ? .opacity : .numericText())
            .padding(.horizontal, 12)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(focus?.amountLabel(title, in: shares) ?? title)
            .accessibilityValue(amountValue ?? amount.full)
    }
    
    @ViewBuilder
    private var chart: some View {
        if let focus {
            ShareChart(shares: shares, focus: focus)
                .padding(.top, Metrics.blockSpacing)
        }
    }
}
