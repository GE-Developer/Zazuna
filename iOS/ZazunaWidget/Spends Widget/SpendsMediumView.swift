//
//  SpendsMediumView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import WidgetKit

struct SpendsMediumView: View {
    let vm: SpendsWidgetViewModel
    
    private let rows = 3
    
    var body: some View {
        content
            .padding(Metrics.widgetInset)
            .widgetURL(vm.journalURL)
    }
}

// MARK: - Builder
extension SpendsMediumView {
    private var content: some View {
        GeometryReader { geometry in
            HStack(spacing: Metrics.widgetInset) {
                summary
                    .frame(width: geometry.size.width * 0.42)
                list
            }
        }
    }
    
    private var summary: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: Metrics.spaceXS) {
                addLink
                Spacer(minLength: Metrics.spaceXS)
                
                if let balance = vm.balance {
                    BalanceBlock(title: vm.balanceTitle, amount: balance, alignment: .trailing)
                }
            }
            Spacer(minLength: Metrics.spaceXS)
            SpendsSummary(vm: vm, amountFont: .title2.bold())
        }
        .padding(.leading, Metrics.widgetTextInset)
        .padding(.vertical, Metrics.widgetTextInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
    
    @ViewBuilder
    private var addLink: some View {
        if let url = vm.addURL {
            Link(destination: url) { AddBadge(title: vm.addTitle) }
        }
    }
    
    private var list: some View {
        VStack(spacing: 0) {
            row(title: vm.regularTitle, amount: vm.regularAmount, color: .payment(hex: nil))
            
            if !vm.isEmpty {
                ForEach(0..<rows, id: \.self) { index in
                    if vm.rows.indices.contains(index) {
                        let row = vm.rows[index]
                        self.row(title: row.slice.title, amount: row.amount, color: .category(index: row.slice.colorIndex))
                    } else {
                        Color.zazuna.clear
                    }
                }
            }
        }
        .widgetCard(padding: Metrics.widgetCardPadding)
    }
    
    private func row(title: String, amount: MoneyStrings, color: ShareColor) -> some View {
        HStack(spacing: Metrics.spaceS) {
            ShareDot(color: color)
                .widgetAccentable()
            Text(title)
                .font(.caption.weight(.medium))
                .fitsOneLine()
            Spacer(minLength: Metrics.spaceXS)
            MoneyLabel(money: amount)
                .font(.caption.monospacedDigit())
                .privacySensitive()
        }
        .foregroundStyle(Color.zazuna.mainText)
        .frame(maxHeight: .infinity)
        .accessibilityElement(children: .combine)
    }
}
